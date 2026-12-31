import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class DesktopBrowserSnapshot {
  const DesktopBrowserSnapshot({
    this.url,
    this.title,
    this.infoJson,
    this.pngBytes,
    this.error,
  });

  final String? url;
  final String? title;
  final String? infoJson;
  final Uint8List? pngBytes;
  final String? error;
}

class DesktopBrowserPlayer {
  DesktopBrowserPlayer._();
  static final instance = DesktopBrowserPlayer._();

  Process? _process;
  WebSocket? _ws;
  int _port = 0;
  int _nextCmdId = 1;
  bool _visibleMode = false;
  final Map<int, Completer<Map<String, dynamic>>> _pending = {};
  final List<String> logs = [];
  Future<void>? _starting;
  String? _lastUrl;
  bool _signalsHooked = false;

  bool get isRunning => _process != null;
  bool get isVisibleMode => _visibleMode;

  void _log(String msg) {
    final ts = DateTime.now().toIso8601String().substring(11, 19);
    logs.insert(0, '[$ts] $msg');
    if (logs.length > 40) logs.removeLast();
    debugPrint('DesktopBrowser: $msg');
  }

  Future<String?> _findBrowserExecutable() async {
    if (Platform.isLinux) {
      for (final cmd in const [
        'brave-browser',
        'google-chrome',
        'chromium',
        'chromium-browser',
        'microsoft-edge',
      ]) {
        try {
          final res = await Process.run('which', [cmd]);
          if (res.exitCode == 0) {
            final path = res.stdout.toString().trim();
            if (path.isNotEmpty) return path;
          }
        } catch (_) {}
      }
    } else if (Platform.isWindows) {
      final pf = Platform.environment['ProgramFiles'] ?? r'C:\Program Files';
      final pf86 =
          Platform.environment['ProgramFiles(x86)'] ??
          r'C:\Program Files (x86)';
      final local = Platform.environment['LOCALAPPDATA'] ?? '';
      final candidates = [
        '$pf\\BraveSoftware\\Brave-Browser\\Application\\brave.exe',
        if (local.isNotEmpty)
          '$local\\BraveSoftware\\Brave-Browser\\Application\\brave.exe',
        '$pf86\\Microsoft\\Edge\\Application\\msedge.exe',
        '$pf\\Microsoft\\Edge\\Application\\msedge.exe',
        '$pf\\Google\\Chrome\\Application\\chrome.exe',
        '$pf86\\Google\\Chrome\\Application\\chrome.exe',
        if (local.isNotEmpty) '$local\\Google\\Chrome\\Application\\chrome.exe',
      ];
      for (final path in candidates) {
        if (File(path).existsSync()) return path;
      }
    } else if (Platform.isMacOS) {
      const candidates = [
        '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
        '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
        '/Applications/Brave Browser.app/Contents/MacOS/Brave Browser',
      ];
      for (final path in candidates) {
        if (File(path).existsSync()) return path;
      }
    }
    return null;
  }

  Future<int> _pickFreePort() async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    return port;
  }

  String _profileDirPath() {
    final home =
        Platform.environment['HOME'] ??
        Platform.environment['LOCALAPPDATA'] ??
        Directory.systemTemp.path;
    return '$home${Platform.pathSeparator}.youtify_desktop_browser';
  }

  File _pidFile() => File('${_profileDirPath()}${Platform.pathSeparator}browser.pid');
  File _portFile() =>
      File('${_profileDirPath()}${Platform.pathSeparator}browser.port');

  Future<bool> _tryAttachToPort(int port) async {
    final client = HttpClient();
    try {
      final req = await client
          .getUrl(Uri.parse('http://127.0.0.1:$port/json/list'))
          .timeout(const Duration(milliseconds: 600));
      final res = await req.close().timeout(const Duration(milliseconds: 600));
      final body = await utf8.decoder.bind(res).join();
      final list = jsonDecode(body) as List;
      String? wsUrl;
      for (final item in list) {
        if (item is Map<String, dynamic> &&
            item['type'] == 'page' &&
            item['webSocketDebuggerUrl'] is String) {
          wsUrl = item['webSocketDebuggerUrl'] as String;
          break;
        }
      }
      if (wsUrl == null) return false;

      _ws = await WebSocket.connect(wsUrl).timeout(const Duration(seconds: 2));
      _port = port;
      _ws!.listen(
        (raw) {
          try {
            final str = raw as String;
            if (!str.contains('"id":')) return;
            final msg = jsonDecode(str) as Map<String, dynamic>;
            final id = msg['id'] as int?;
            if (id != null && _pending.containsKey(id)) {
              _pending.remove(id)!.complete(msg);
            }
          } catch (_) {}
        },
        onDone: () {
          _ws = null;
          for (final c in _pending.values) {
            if (!c.isCompleted) c.complete({});
          }
          _pending.clear();
        },
        onError: (_) {
          _ws = null;
        },
      );
      await _sendCdp('Page.enable', {});
      await _sendCdp('Runtime.enable', {});
      _hookExitSignals();
      _log('Attached to existing browser on port $port');
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>?> tryAttachAndGetActiveState() async {
    if (_ws == null || _ws!.readyState != WebSocket.open) {
      try {
        final f = _portFile();
        if (!f.existsSync()) return null;
        final savedPort = int.tryParse(f.readAsStringSync().trim());
        if (savedPort == null || savedPort <= 0) return null;
        final ok = await _tryAttachToPort(savedPort);
        if (!ok) return null;
      } catch (_) {
        return null;
      }
    }
    final raw = await evalJs('''
      (function() {
        var v = document.querySelector('video');
        return JSON.stringify({
          active: !!(window.location && window.location.href && window.location.href.indexOf('youtube.com/watch') !== -1),
          url: window.location ? window.location.href : '',
          isPlaying: v ? !v.paused : false
        });
      })();
    ''');
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> _killOrphanedBrowser() async {
    try {
      final f = _pidFile();
      if (f.existsSync()) {
        final pid = int.tryParse(f.readAsStringSync().trim());
        f.deleteSync();
        if (pid != null && pid > 0) {
          Process.killPid(pid);
        }
      }
    } catch (_) {}
    if (Platform.isLinux || Platform.isMacOS) {
      try {
        await Process.run('pkill', ['-f', '[y]outify_desktop_browser']);
      } catch (_) {}
    }
    try {
      final lock = File('${_profileDirPath()}${Platform.pathSeparator}SingletonLock');
      if (lock.existsSync()) lock.deleteSync();
    } catch (_) {}
  }

  void _hookExitSignals() {
    if (_signalsHooked || Platform.isWindows) return;
    _signalsHooked = true;
    try {
      ProcessSignal.sigint.watch().listen((_) => dispose());
      ProcessSignal.sigterm.watch().listen((_) => dispose());
    } catch (_) {}
  }

  Future<void> _ensureStarted({bool? visible}) async {
    if (visible != null && visible != _visibleMode && _process != null) {
      await dispose();
    }
    if (visible != null) _visibleMode = visible;

    if (_ws != null && _ws!.readyState == WebSocket.open) return;
    if (_starting != null) {
      await _starting;
      return;
    }

    final completer = Completer<void>();
    _starting = completer.future;
    try {
      final exe = await _findBrowserExecutable();
      if (exe == null) {
        _log('No Chromium/Chrome/Edge browser found on system.');
        return;
      }
      _port = await _pickFreePort();
      final profileDir = _profileDirPath();
      Directory(profileDir).createSync(recursive: true);
      if (_portFile().existsSync()) {
        final savedPort = int.tryParse(_portFile().readAsStringSync().trim());
        if (savedPort != null && savedPort > 0) {
          if (await _tryAttachToPort(savedPort)) {
            return;
          }
        }
      }
      await _killOrphanedBrowser();
      _hookExitSignals();

      final args = <String>[
        if (!_visibleMode) '--headless=new',
        '--remote-debugging-port=$_port',
        '--user-data-dir=$profileDir',
        '--autoplay-policy=no-user-gesture-required',
        '--disable-blink-features=AutomationControlled',
        '--no-first-run',
        '--no-default-browser-check',
        '--disable-background-timer-throttling',
        '--disable-backgrounding-occluded-windows',
        '--disable-renderer-backgrounding',
        if (!_visibleMode) '--window-size=1280,720',
        'https://www.youtube.com',
      ];

      _log('Starting $exe (headless=${!_visibleMode}, port=$_port)');
      _process = await Process.start(exe, args);
      try {
        _pidFile().writeAsStringSync('${_process!.pid}');
        _portFile().writeAsStringSync('$_port');
      } catch (_) {}
      _process!.exitCode.then((code) {
        _log('Browser exited with code $code');
        _process = null;
        _ws = null;
        try {
          if (_pidFile().existsSync()) _pidFile().deleteSync();
        } catch (_) {}
      });

      final client = HttpClient();
      String? wsUrl;
      for (var i = 0; i < 30; i++) {
        await Future.delayed(const Duration(milliseconds: 200));
        try {
          final req = await client.getUrl(
            Uri.parse('http://127.0.0.1:$_port/json/list'),
          );
          final res = await req.close();
          final body = await utf8.decoder.bind(res).join();
          final list = jsonDecode(body) as List;
          for (final item in list) {
            if (item is Map<String, dynamic> &&
                item['type'] == 'page' &&
                item['webSocketDebuggerUrl'] is String) {
              wsUrl = item['webSocketDebuggerUrl'] as String;
              break;
            }
          }
          if (wsUrl != null) break;
        } catch (_) {}
      }
      client.close(force: true);

      if (wsUrl == null) {
        _log('Could not connect to browser DevTools port $_port');
        return;
      }

      _ws = await WebSocket.connect(wsUrl);
      _ws!.listen(
        (raw) {
          try {
            final str = raw as String;
            if (!str.contains('"id":')) return;
            final msg = jsonDecode(str) as Map<String, dynamic>;
            final id = msg['id'] as int?;
            if (id != null && _pending.containsKey(id)) {
              _pending.remove(id)!.complete(msg);
            }
          } catch (_) {}
        },
        onDone: () {
          _ws = null;
          for (final c in _pending.values) {
            if (!c.isCompleted) c.complete({});
          }
          _pending.clear();
        },
        onError: (_) {
          _ws = null;
        },
      );

      await _sendCdp('Page.enable', {});
      await _sendCdp('Runtime.enable', {});
      await _sendCdp('Page.addScriptToEvaluateOnNewDocument', {
        'source': _patchScript,
      });
      _log('Connected to background browser CDP');
    } catch (e) {
      _log('Browser start error: $e');
    } finally {
      _starting = null;
      if (!completer.isCompleted) completer.complete();
    }
  }

  Future<Map<String, dynamic>> _sendCdp(
    String method,
    Map<String, dynamic> params,
  ) async {
    final ws = _ws;
    if (ws == null || ws.readyState != WebSocket.open) return {};
    final id = _nextCmdId++;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    ws.add(jsonEncode({'id': id, 'method': method, 'params': params}));
    try {
      return await completer.future.timeout(const Duration(seconds: 6));
    } catch (_) {
      _pending.remove(id);
      return {};
    }
  }

  static const String _patchScript = '''
    (function() {
      if (window.__youtifyAdBlockV4) return;
      window.__youtifyAdBlockV4 = true;
      try {
        Object.defineProperty(navigator, 'webdriver', { get: function() { return false; }, configurable: true });
        Object.defineProperty(document, 'hidden', { get: function() { return false; }, configurable: true });
        Object.defineProperty(document, 'visibilityState', { get: function() { return 'visible'; }, configurable: true });
        window.addEventListener('visibilitychange', function(e) { e.stopImmediatePropagation(); }, true);
        document.addEventListener('visibilitychange', function(e) { e.stopImmediatePropagation(); }, true);
        window.addEventListener('pagehide', function(e) { e.stopImmediatePropagation(); }, true);
        window.addEventListener('blur', function(e) { e.stopImmediatePropagation(); }, true);
      } catch (e) {}

      function isAdUrl(u) {
        if (!u) return false;
        u = String(u).toLowerCase();
        return u.indexOf('doubleclick.net') !== -1 ||
          u.indexOf('googlesyndication.com') !== -1 ||
          u.indexOf('googleadservices.com') !== -1 ||
          u.indexOf('adservice.google.') !== -1 ||
          u.indexOf('/pagead/') !== -1 ||
          u.indexOf('/api/stats/ads') !== -1 ||
          u.indexOf('/ptracking') !== -1 ||
          u.indexOf('/get_midroll_info') !== -1;
      }

      function pruneAds(obj) {
        if (!obj || typeof obj !== 'object') return obj;
        try {
          delete obj.adPlacements;
          delete obj.playerAds;
          delete obj.adSlots;
          delete obj.adBreakHeartbeatParams;
        } catch (e) {}
        return obj;
      }

      try {
        if (window.ytInitialPlayerResponse) {
          pruneAds(window.ytInitialPlayerResponse);
        }
        var _ytResp = window.ytInitialPlayerResponse;
        Object.defineProperty(window, 'ytInitialPlayerResponse', {
          configurable: true,
          get: function() { return _ytResp; },
          set: function(val) { _ytResp = pruneAds(val); }
        });
      } catch (e) {}

      try {
        var origFetch = window.fetch;
        if (origFetch) {
          window.fetch = function(input, init) {
            var url = typeof input === 'string' ? input : (input && input.url ? input.url : '');
            if (isAdUrl(url)) {
              return Promise.resolve(new Response('', { status: 204 }));
            }
            var p = origFetch.apply(this, arguments);
            if (url.indexOf('/youtubei/v1/player') !== -1) {
              return p.then(function(res) {
                try {
                  var cloned = res.clone();
                  return cloned.text().then(function(txt) {
                    try {
                      var data = JSON.parse(txt);
                      pruneAds(data);
                      return new Response(JSON.stringify(data), {
                        status: res.status,
                        statusText: res.statusText,
                        headers: res.headers
                      });
                    } catch (e) {
                      return res;
                    }
                  });
                } catch (e) {
                  return res;
                }
              });
            }
            return p;
          };
        }
      } catch (e) {}

      setInterval(function() {
        try {
          var player = document.getElementById('movie_player');
          var video = document.querySelector('video');
          var adShowing = (player && (player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting'))) ||
            !!document.querySelector('.ad-showing, .ad-interrupting');
          if (adShowing && video) {
            video.muted = true;
            video.playbackRate = 16;
            if (isFinite(video.duration) && video.duration > 0) {
              video.currentTime = Math.max(0, video.duration - 0.05);
            }
            var skip = document.querySelector('.ytp-skip-ad-button, .ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button__text');
            if (skip) skip.click();
          } else if (video) {
            if (video.muted) video.muted = false;
            if (video.playbackRate > 2) video.playbackRate = 1;
          }
        } catch (e) {}
      }, 300);
    })();
  ''';

  Future<void> warmup() async {
    await _ensureStarted();
  }

  Future<void> loadUrl(String url, {bool forceNavigate = false}) async {
    _lastUrl = url;
    await _ensureStarted();
    if (_ws == null) return;

    final uri = Uri.tryParse(url);
    final videoId = uri?.queryParameters['v'];
    if (!forceNavigate && videoId != null && videoId.isNotEmpty) {
      final tRaw = (uri?.queryParameters['t'] ?? '0').replaceAll('s', '');
      final startSec = int.tryParse(tRaw) ?? 0;
      final switched = await evalJs('''
        (function() {
          var p = document.getElementById('movie_player');
          var hasErr = !!document.querySelector('.ytp-error');
          if (!hasErr && p && typeof p.loadVideoById === 'function' && window.location && window.location.href.indexOf('youtube.com/watch') !== -1) {
            p.loadVideoById(${jsonEncode(videoId)}, $startSec);
            if (p.playVideo) p.playVideo();
            return '1';
          }
          return '0';
        })();
      ''');
      if (switched == '1') {
        _log('Fast-switched to $videoId');
        return;
      }
    }

    _log('Loading $url');
    await _sendCdp('Page.navigate', {'url': url});
  }

  Future<void> toggleVisibleMode() async {
    final nextVisible = !_visibleMode;
    await _ensureStarted(visible: nextVisible);
    if (_lastUrl != null && _lastUrl!.isNotEmpty) {
      await loadUrl(_lastUrl!);
    }
  }

  Future<String?> evalJs(String script) async {
    if (_ws == null || _ws!.readyState != WebSocket.open) return null;
    final res = await _sendCdp('Runtime.evaluate', {
      'expression': script,
      'returnByValue': true,
      'awaitPromise': false,
    });
    final value = res['result']?['result']?['value'];
    if (value == null) return null;
    return value is String ? value : jsonEncode(value);
  }

  Future<void> setVolume(double volume) async {
    final v = volume.clamp(0.0, 1.0);
    await evalJs(
      'var v=document.querySelector("video");if(v)v.volume=$v;',
    );
  }

  Future<void> stop() async {
    await evalJs('var v=document.querySelector("video");if(v)v.pause();');
  }

  Future<DesktopBrowserSnapshot> captureDebugSnapshot() async {
    if (_ws == null || _ws!.readyState != WebSocket.open) {
      return const DesktopBrowserSnapshot(
        error: 'Background browser is not running yet. Play a song first.',
      );
    }
    final infoRaw = await evalJs('''
      (function() {
        var p = document.getElementById('movie_player');
        var v = document.querySelector('video');
        return JSON.stringify({
          url: window.location.href,
          title: document.title,
          state: p && p.getPlayerState ? p.getPlayerState() : -99,
          adShowing: !!(p && (p.classList.contains('ad-showing') || p.classList.contains('ad-interrupting'))),
          t: v && isFinite(v.currentTime) ? v.currentTime : 0,
          d: v && isFinite(v.duration) ? v.duration : 0,
          paused: v ? !!v.paused : true,
          readyState: v ? v.readyState : 0
        });
      })();
    ''');
    String? url;
    String? title;
    if (infoRaw != null) {
      try {
        final parsed = jsonDecode(infoRaw) as Map<String, dynamic>;
        url = parsed['url'] as String?;
        title = parsed['title'] as String?;
      } catch (_) {}
    }
    final shot = await _sendCdp('Page.captureScreenshot', {'format': 'png'});
    final b64 = shot['result']?['data'] as String?;
    final png = b64 != null ? base64Decode(b64) : null;
    return DesktopBrowserSnapshot(
      url: url,
      title: title,
      infoJson: infoRaw,
      pngBytes: png,
    );
  }

  Future<void> dispose() async {
    try {
      if (_ws != null && _ws!.readyState == WebSocket.open) {
        await _sendCdp('Browser.close', {}).timeout(
          const Duration(milliseconds: 500),
          onTimeout: () => {},
        );
      }
    } catch (_) {}
    try {
      await _ws?.close();
    } catch (_) {}
    _ws = null;
    try {
      _process?.kill();
    } catch (_) {}
    _process = null;
    try {
      if (_portFile().existsSync()) _portFile().deleteSync();
    } catch (_) {}
    await _killOrphanedBrowser();
  }
}
