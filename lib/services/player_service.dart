import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart' as ja;
import 'package:just_audio_background/just_audio_background.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_models.dart';
import 'auth_service.dart';
import 'desktop_browser_player.dart';
import 'favorites_service.dart';
import 'room_service.dart';

enum RepeatMode { off, all, one }

enum ShuffleMode { off, shuffle, smart }

class PlayerService extends ChangeNotifier {
  PlayerService._();
  static final instance = PlayerService._();

  static const _bgChannel = MethodChannel('youtify/bg_service');
  static const _stateKey = 'youtify_playback_state_v1';

  bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Timer? _webTimer;

  ja.AudioPlayer? _audioPlayer;
  StreamSubscription<ja.PlayerState>? _audioStateSub;
  StreamSubscription<Duration>? _audioPosSub;
  StreamSubscription<Duration?>? _audioDurSub;

  bool _initialized = false;
  bool _usingNativeAudio = false;
  bool _needsRestoreLoad = false;
  Duration? _pendingResumePosition;
  Duration _lastKnownPosition = Duration.zero;
  DateTime _lastPersistedAt = DateTime.fromMillisecondsSinceEpoch(0);

  Video? _currentVideo;
  List<Video> _queue = const [];
  String _queueTitle = 'Youtify';
  int _currentIndex = -1;
  int _manualQueueCount = 0;

  bool _isPlaying = false;
  bool _desiredPlaying = false;
  bool _isBuffering = false;
  ShuffleMode _shuffleMode = ShuffleMode.off;
  bool _loadingSmartShuffle = false;
  final Map<String, List<Video>> _recommendedCache = {};
  List<Video>? _savedUnqueuedTail;
  String? _savedUnqueuedSeedId;
  RepeatMode _repeatMode = RepeatMode.off;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 1.0;
  int? _errorCode;
  final List<String> _debugLogs = [];

  DateTime _playPauseLockUntil = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _seekLockUntil = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastProgressAt = DateTime.now();
  int _stallRecoveryStage = 0;
  int _playbackGeneration = 0;
  int _lastEndedGeneration = -1;
  bool _isPollingWeb = false;
  Duration? _seekingTo;
  String? _listenTrackId;
  int _accumulatedListenMs = 0;
  bool _listenCounted = false;
  DateTime? _lastListenTick;

  void _resetListenTracking([String? trackId]) {
    _listenTrackId = trackId;
    _accumulatedListenMs = 0;
    _listenCounted = false;
    _lastListenTick = null;
  }

  void _trackListenProgress(bool isCurrentlyPlaying) {
    final video = _currentVideo;
    if (video == null || _listenCounted) return;
    if (_listenTrackId != video.id) {
      _resetListenTracking(video.id);
    }
    if (!isCurrentlyPlaying) {
      _lastListenTick = null;
      return;
    }
    final now = DateTime.now();
    if (_lastListenTick != null) {
      final delta = now.difference(_lastListenTick!).inMilliseconds;
      if (delta > 0 && delta <= 2500) {
        _accumulatedListenMs += delta;
      }
    }
    _lastListenTick = now;
    if (_duration.inMilliseconds > 0 &&
        _accumulatedListenMs >= (_duration.inMilliseconds / 3).round()) {
      _listenCounted = true;
      AuthService.instance.incrementPlayedCount();
    }
  }

  Video? get currentVideo => _currentVideo;
  List<Video> get queue => List.unmodifiable(_queue);
  String get queueTitle => _queueTitle;
  int get currentIndex => _currentIndex;
  int get manualQueueCount => _manualQueueCount;

  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  bool get isBackgroundAudio => true;
  bool get usesWebView => _currentVideo != null && !_usingNativeAudio;
  bool get isLoading =>
      _currentVideo != null &&
      (_isBuffering ||
          (_desiredPlaying &&
              _duration == Duration.zero &&
              _errorCode == null));
  bool get isShuffle => _shuffleMode != ShuffleMode.off;
  ShuffleMode get shuffleMode => _shuffleMode;
  bool get isSmartShuffle => _shuffleMode == ShuffleMode.smart;
  bool get isLoadingSmartShuffle => _loadingSmartShuffle;
  RepeatMode get repeatMode => _repeatMode;
  bool get isRepeat => _repeatMode != RepeatMode.off;
  bool get isRepeatOne => _repeatMode == RepeatMode.one;
  Duration get position => _position;
  Duration get duration => _duration;
  double get volume => _volume;
  int? get errorCode => _errorCode;
  List<String> get debugLogs => List.unmodifiable(_debugLogs);

  void _addDebugLog(String msg) {
    final ts = DateTime.now().toIso8601String().substring(11, 19);
    _debugLogs.insert(0, '[$ts] $msg');
    if (_debugLogs.length > 30) _debugLogs.removeLast();
    debugPrint('YoutifyPlayer: $msg');
  }

  bool get inPlaylist => _queue.length > 1 && _currentIndex >= 0;
  bool get hasQueue => _queue.isNotEmpty && _currentIndex >= 0;
  bool get canPrevious => inPlaylist && (_currentIndex > 0 || isRepeat);
  bool get canNext =>
      inPlaylist && (_currentIndex < _queue.length - 1 || isRepeat);

  double get progress {
    if (_duration.inMilliseconds <= 0) return 0;
    return (_position.inMilliseconds / _duration.inMilliseconds).clamp(
      0.0,
      1.0,
    );
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _bgChannel.setMethodCallHandler(_handleNativeAction);
    }
    FavoritesService.instance.addListener(_syncNotification);
    if (_isDesktop) {
      try {
        JustAudioMediaKit.ensureInitialized(
          linux: true,
          windows: true,
          macOS: true,
        );
        _addDebugLog('JustAudioMediaKit initialized');
        unawaited(DesktopBrowserPlayer.instance.warmup());
      } catch (e) {
        _addDebugLog('JustAudioMediaKit init error: $e');
      }
    } else if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        await JustAudioBackground.init(
          androidNotificationChannelId: 'com.chetankk.youtify.audio',
          androidNotificationChannelName: 'Youtify Playback',
          androidNotificationOngoing: true,
        );
      } catch (e) {
        debugPrint('JustAudioBackground init failed: $e');
      }
    }
    await _restoreState();
  }

  Future<void> _handleNativeAction(MethodCall call) async {
    if (call.method != 'onMediaAction') return;
    final args = call.arguments as Map?;
    final action = args?['action'] as String?;
    final value = (args?['value'] as num?)?.toInt();
    switch (action) {
      case 'play':
        if (!_isPlaying) await togglePlayPause();
      case 'pause':
        if (_isPlaying) await togglePlayPause();
      case 'toggle':
        await togglePlayPause();
      case 'next':
        next();
      case 'previous':
        previous();
      case 'seek':
        if (value != null) {
          await seekTo(Duration(milliseconds: value));
        }
      case 'like':
        final video = _currentVideo;
        if (video != null) {
          await FavoritesService.instance.toggle(video);
          _syncNotification();
        }
    }
  }

  void _syncNotification() {
    final video = _currentVideo;
    if (video == null ||
        _usingNativeAudio ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _bgChannel
        .invokeMethod<void>('updatePlayback', {
          'title': video.title,
          'artist': video.artist,
          'artwork': video.resolvedArtworkUrl,
          'isPlaying': _isPlaying,
          'positionMs': _position.inMilliseconds,
          'durationMs': _duration.inMilliseconds,
          'isLiked': FavoritesService.instance.isFavorite(video.id),
        })
        .catchError((_) {});
  }

  Future<void> _restoreState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_stateKey);
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final videoJson = data['video'] as Map<String, dynamic>?;
      if (videoJson == null) return;
      final restored = Video.fromJson(videoJson);
      if (restored.id.isEmpty) return;

      _currentVideo = restored;
      _queueTitle = data['queueTitle'] as String? ?? 'Youtify';
      final rawQueue = data['queue'] as List? ?? [];
      _queue = rawQueue
          .whereType<Map<String, dynamic>>()
          .map(Video.fromJson)
          .where((v) => v.id.isNotEmpty)
          .toList();
      _currentIndex = (data['currentIndex'] as num?)?.toInt() ?? -1;
      _manualQueueCount = (data['manualQueueCount'] as num?)?.toInt() ?? 0;
      _position = Duration(
        milliseconds: (data['positionMs'] as num?)?.toInt() ?? 0,
      );
      _duration = Duration(
        milliseconds: (data['durationMs'] as num?)?.toInt() ?? 0,
      );
      _usingNativeAudio = restored.hasBackgroundAudio;
      _needsRestoreLoad = true;
      _isPlaying = false;
      _desiredPlaying = false;
      _isBuffering = false;

      if (!_usingNativeAudio &&
          (_isDesktop ||
              (!kIsWeb && defaultTargetPlatform == TargetPlatform.android))) {
        try {
          final activeState = _isDesktop
              ? await DesktopBrowserPlayer.instance
                    .tryAttachAndGetActiveState()
              : await _bgChannel.invokeMapMethod<String, dynamic>(
                  'getActiveState',
                );
          final active = activeState?['active'] == true;
          final activeUrl = activeState?['url'] as String? ?? '';
          if (active && activeUrl.contains(restored.id)) {
            final wasPlaying = activeState?['isPlaying'] == true;
            _needsRestoreLoad = false;
            _isPlaying = wasPlaying;
            _desiredPlaying = wasPlaying;
            _lastKnownPosition = _position;
            _lastProgressAt = DateTime.now();
            _ensureWebTimer();
            notifyListeners();
            unawaited(_pollWebVideo());
            return;
          }
        } catch (_) {}
      }

      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persistState({bool force = false}) async {
    final video = _currentVideo;
    if (video == null) return;
    final now = DateTime.now();
    if (!force &&
        now.difference(_lastPersistedAt) < const Duration(seconds: 2)) {
      return;
    }
    _lastPersistedAt = now;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _stateKey,
        jsonEncode({
          'video': video.toJson(),
          'queueTitle': _queueTitle,
          'queue': _queue.take(50).map((v) => v.toJson()).toList(),
          'currentIndex': _currentIndex,
          'manualQueueCount': _manualQueueCount,
          'positionMs': _position.inMilliseconds,
          'durationMs': _duration.inMilliseconds,
        }),
      );
    } catch (_) {}
  }

  Future<String?> _evalWebJs(String script) async {
    if (_isDesktop) {
      return DesktopBrowserPlayer.instance.evalJs(script);
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _bgChannel
          .invokeMethod<String>('evalJs', {'script': script})
          .timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  void _ensureWebTimer() {
    _webTimer ??= Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _pollWebVideo(),
    );
  }

  Future<void> _pollWebVideo() async {
    final video = _currentVideo;
    if (video == null || _usingNativeAudio || _isPollingWeb) return;
    _isPollingWeb = true;
    final gen = _playbackGeneration;
    try {
      final expectedIdJson = jsonEncode(video.id);
      final raw = await _evalWebJs('''
        (function() {
          var expectedId = $expectedIdJson;
          var href = (window.location && window.location.href) ? window.location.href : '';
          var p = document.getElementById('movie_player');
          var v = document.querySelector('video');
          if (!p && !v) return "";
          var vData = (p && typeof p.getVideoData === 'function') ? p.getVideoData() : null;
          var vid = (vData && vData.video_id) ? vData.video_id : '';
          if (vid && vid !== expectedId) return "";
          if (!vid && href.indexOf(expectedId) === -1) return "";
          var state = (p && typeof p.getPlayerState === 'function') ? p.getPlayerState() : (v && v.ended ? 0 : (v && v.paused ? 2 : 1));
          var t = (p && typeof p.getCurrentTime === 'function') ? p.getCurrentTime() : (v ? v.currentTime : 0);
          var d = (p && typeof p.getDuration === 'function') ? p.getDuration() : (v ? v.duration : 0);
          var hasErr = !!document.querySelector('.ytp-error');
          return JSON.stringify({
            t: isFinite(t) ? t : 0,
            d: isFinite(d) ? d : 0,
            s: state,
            err: hasErr
          });
        })();
      ''');
      if (gen != _playbackGeneration || _currentVideo?.id != video.id) {
        return;
      }
      if (raw == null || raw.isEmpty || raw == 'null' || raw == '""') {
        await _checkStallRecovery(t: _position.inMilliseconds / 1000.0);
        return;
      }
      dynamic decoded = jsonDecode(raw);
      if (decoded is String) {
        if (decoded.isEmpty) return;
        decoded = jsonDecode(decoded);
      }
      if (decoded is! Map<String, dynamic>) return;

      final t = (decoded['t'] as num?)?.toDouble() ?? 0;
      final d = (decoded['d'] as num?)?.toDouble() ?? 0;
      final ytState = (decoded['s'] as num?)?.toInt() ?? -1;
      final hasYtError = decoded['err'] == true;
      if (hasYtError && _desiredPlaying && _isDesktop) {
        final resumePos = _lastKnownPosition > Duration.zero
            ? _lastKnownPosition
            : _position;
        final resumeSec = resumePos.inSeconds;
        final reloadUrl = resumeSec > 0
            ? 'https://www.youtube.com/watch?v=${video.id}&t=${resumeSec}s'
            : 'https://www.youtube.com/watch?v=${video.id}';
        _lastProgressAt = DateTime.now();
        await DesktopBrowserPlayer.instance.loadUrl(
          reloadUrl,
          forceNavigate: true,
        );
        return;
      }
      // YouTube getPlayerState: -1 unstarted, 0 ended, 1 playing, 2 paused, 3 buffering, 5 cued
      final ended = ytState == 0;
      final paused = ytState == 2 || ytState == 5 || ytState == -1;
      final isPlayingState = ytState == 1;

      var changed = false;
      if (d > 0) {
        final nextDur = Duration(milliseconds: (d * 1000).round());
        if (_duration != nextDur) {
          _duration = nextDur;
          _lastProgressAt = DateTime.now();
          changed = true;
        }
        final resumeAt = _pendingResumePosition;
        if (resumeAt != null &&
            resumeAt > Duration.zero &&
            (ytState == 1 || ytState == 2)) {
          _pendingResumePosition = null;
          if ((t * 1000).round() < resumeAt.inMilliseconds - 3000) {
            await seekTo(resumeAt);
          }
        }
      }

      final nextPos = Duration(milliseconds: (t * 1000).round());
      final isTimeAdvancing =
          (nextPos - _position).abs() >= const Duration(milliseconds: 100) &&
          _seekingTo == null;
      if (isTimeAdvancing || !_desiredPlaying) {
        _lastProgressAt = DateTime.now();
        _stallRecoveryStage = 0;
      }
      _trackListenProgress(isPlayingState);
      if (isTimeAdvancing &&
          nextPos > Duration.zero &&
          _pendingResumePosition == null) {
        _lastKnownPosition = nextPos;
      }
      final suppressZeroReset =
          nextPos == Duration.zero &&
          _position > Duration.zero &&
          (_pendingResumePosition != null || ytState != 1);
      final targetSeek = _seekingTo;
      if (targetSeek != null) {
        final reachedTarget =
            (nextPos - targetSeek).abs() <= const Duration(seconds: 2);
        if (reachedTarget || DateTime.now().isAfter(_seekLockUntil)) {
          _seekingTo = null;
          if (!suppressZeroReset) {
            _position = _duration > Duration.zero && nextPos > _duration
                ? _duration
                : nextPos;
            changed = true;
          }
        }
      } else if (DateTime.now().isAfter(_seekLockUntil) && !suppressZeroReset) {
        if ((nextPos - _position).abs() >= const Duration(milliseconds: 200)) {
          _position = _duration > Duration.zero && nextPos > _duration
              ? _duration
              : nextPos;
          changed = true;
          _persistState();
        }
      }

      final buffering =
          d <= 0 ||
          (_seekingTo != null && !isPlayingState) ||
          (ytState == 3 && !isPlayingState && !isTimeAdvancing);
      if (_isBuffering != buffering) {
        _isBuffering = buffering;
        changed = true;
      }

      if (DateTime.now().isAfter(_playPauseLockUntil) && _seekingTo == null) {
        final playing = isPlayingState || (_desiredPlaying && ytState == 3);
        if (_isPlaying != playing && !paused) {
          _isPlaying = playing;
          _desiredPlaying = playing;
          changed = true;
        } else if (paused && _isPlaying && !_desiredPlaying) {
          _isPlaying = false;
          changed = true;
        } else if (ytState == 2 && _isPlaying && d > 0 && !buffering) {
          _isPlaying = false;
          _desiredPlaying = false;
          changed = true;
        }
      }

      if (changed) {
        notifyListeners();
        _syncNotification();
      }

      final validEnd =
          ended &&
          d > 0 &&
          (t >= d - 2.0 || _lastKnownPosition > Duration.zero);
      if (validEnd) {
        if (_lastEndedGeneration == gen) return;
        _lastEndedGeneration = gen;
        if (_repeatMode == RepeatMode.one && _currentVideo != null) {
          await seekTo(Duration.zero);
          await _evalWebJs(
            "var p=document.getElementById('movie_player');if(p&&p.playVideo)p.playVideo();else{var v=document.querySelector('video');if(v)v.play();}",
          );
          _lastEndedGeneration = -1;
        } else if (canNext) {
          next();
        } else {
          _isPlaying = false;
          _desiredPlaying = false;
          notifyListeners();
          await _bgChannel.invokeMethod<void>('stop');
        }
      } else {
        await _checkStallRecovery(t: t);
      }
    } catch (_) {
    } finally {
      if (gen == _playbackGeneration) {
        _isPollingWeb = false;
      }
    }
  }

  Future<void> _checkStallRecovery({required double t}) async {
    if (!_desiredPlaying || _currentVideo == null || _usingNativeAudio) return;
    final stalledFor = DateTime.now().difference(_lastProgressAt);
    if (stalledFor >= const Duration(seconds: 25) && _stallRecoveryStage <= 2) {
      _stallRecoveryStage = 3;
      _lastProgressAt = DateTime.now();
      final resumePos = _lastKnownPosition > Duration.zero
          ? _lastKnownPosition
          : _position;
      await _playDesktopWebYoutube(
        _currentVideo!,
        resumeFrom: resumePos > Duration.zero ? resumePos : null,
      );
      return;
    }
    if (_duration == Duration.zero) {
      // Wait for initial page load to finish without interrupting it with reloads.
      return;
    }
    if (stalledFor >= const Duration(seconds: 8) && _stallRecoveryStage < 2) {
      _stallRecoveryStage = 2;
      await _evalWebJs(
        "var p=document.getElementById('movie_player');if(p&&p.seekTo){p.seekTo($t,true);if(p.playVideo)p.playVideo();}else{var v=document.querySelector('video');if(v){v.currentTime=$t;v.play().catch(function(){});}}",
      );
      return;
    }
    if (stalledFor >= const Duration(seconds: 4) && _stallRecoveryStage < 1) {
      _stallRecoveryStage = 1;
      await _evalWebJs(
        "var p=document.getElementById('movie_player');if(p&&p.playVideo)p.playVideo();else{var v=document.querySelector('video');if(v)v.play().catch(function(){});}",
      );
    }
  }

  void _ensureAudioPlayer() {
    if (_audioPlayer != null) return;
    final player = ja.AudioPlayer();
    player.setVolume(_volume);
    _audioPlayer = player;

    _audioStateSub = player.playerStateStream.listen((state) {
      if (!_usingNativeAudio) return;
      final buffering =
          state.processingState == ja.ProcessingState.loading ||
          state.processingState == ja.ProcessingState.buffering;
      var changed = false;
      if (_isBuffering != buffering) {
        _isBuffering = buffering;
        changed = true;
      }
      if (DateTime.now().isAfter(_playPauseLockUntil) &&
          _isPlaying != state.playing) {
        _isPlaying = state.playing;
        _desiredPlaying = state.playing;
        changed = true;
      }
      if (changed) {
        notifyListeners();
        _syncNotification();
      }

      if (state.processingState == ja.ProcessingState.completed) {
        if (_repeatMode == RepeatMode.one && _currentVideo != null) {
          _position = Duration.zero;
          _desiredPlaying = true;
          _isPlaying = true;
          notifyListeners();
          player.seek(Duration.zero);
          player.play();
        } else if (canNext) {
          next();
        } else {
          _isPlaying = false;
          _desiredPlaying = false;
          notifyListeners();
        }
      }
    });

    _audioPosSub = player.positionStream.listen((pos) {
      if (!_usingNativeAudio) return;
      if (DateTime.now().isBefore(_seekLockUntil)) return;
      if ((pos - _position).abs() >= const Duration(milliseconds: 200)) {
        _position = pos;
        notifyListeners();
        _persistState();
      }
      _trackListenProgress(_isPlaying);
    });

    _audioDurSub = player.durationStream.listen((dur) {
      if (!_usingNativeAudio || dur == null) return;
      if (_duration != dur) {
        _duration = dur;
        notifyListeners();
      }
    });
  }

  void playTrack(
    Video video, {
    List<Video>? queue,
    String? queueTitle,
    bool preserveManualQueue = true,
    int? manualQueueCountOverride,
  }) {
    _resetListenTracking(video.id);
    _needsRestoreLoad = false;
    _pendingResumePosition = null;
    _savedUnqueuedTail = null;
    _savedUnqueuedSeedId = null;

    final preservedManual = <Video>[];
    if (manualQueueCountOverride == null &&
        preserveManualQueue &&
        _manualQueueCount > 0 &&
        _currentIndex >= 0 &&
        _queue.isNotEmpty) {
      final start = _currentIndex + 1;
      final end = (_currentIndex + 1 + _manualQueueCount).clamp(
        0,
        _queue.length,
      );
      if (start < end) {
        for (final t in _queue.sublist(start, end)) {
          if (t.id != video.id) {
            preservedManual.add(t);
          }
        }
      }
    }

    if (queue != null && queue.length > 1) {
      _queue = List<Video>.from(queue);
      _queueTitle = (queueTitle != null && queueTitle.isNotEmpty)
          ? queueTitle
          : 'Playlist';
      _currentIndex = _queue.indexWhere((item) => item.id == video.id);
      if (_currentIndex < 0) {
        _queue = [video];
        _queueTitle = 'Youtify';
        _currentIndex = 0;
      }
    } else {
      _queue = [video];
      _queueTitle = 'Youtify';
      _currentIndex = 0;
    }

    if (preservedManual.isNotEmpty) {
      _queue = List<Video>.from(_queue)
        ..insertAll(_currentIndex + 1, preservedManual);
      _manualQueueCount = preservedManual.length;
    } else {
      _manualQueueCount = manualQueueCountOverride ?? 0;
    }

    _playVideo(video);
    if (_shuffleMode == ShuffleMode.shuffle &&
        preserveManualQueue &&
        manualQueueCountOverride == null) {
      _applyNormalShuffleForCurrent();
    } else if (_shuffleMode == ShuffleMode.smart &&
        !RoomService.instance.inRoom &&
        preserveManualQueue &&
        manualQueueCountOverride == null) {
      _applySmartShuffleForCurrent();
    }
  }

  void clearManualQueue() {
    if (_manualQueueCount <= 0 || _currentIndex < 0 || _queue.isEmpty) return;
    final start = _currentIndex + 1;
    final end = (_currentIndex + 1 + _manualQueueCount).clamp(0, _queue.length);
    if (start < end) {
      _queue = List<Video>.from(_queue)..removeRange(start, end);
    }
    _manualQueueCount = 0;
    notifyListeners();
    _persistState(force: true);
  }

  Future<List<Video>> fetchRelatedTracks(String videoId) async {
    final cached = _recommendedCache[videoId];
    if (cached != null) return cached;
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) return const [];
    try {
      final response = await http
          .get(Uri.parse('$base/youtube/related/$videoId'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return const [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (data['items'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(Video.fromJson)
          .where((v) => v.id.isNotEmpty)
          .toList();
      if (items.isNotEmpty) {
        _recommendedCache[videoId] = items;
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  void _replaceUnqueuedTail(String seedVideoId, List<Video> newTail) {
    if (_currentVideo?.id != seedVideoId || _currentIndex < 0) {
      return;
    }
    final keepEnd = (_currentIndex + 1 + _manualQueueCount).clamp(
      0,
      _queue.length,
    );
    final head = _queue.sublist(0, keepEnd);
    final existingIds = head.map((t) => t.id).toSet();
    final filtered = newTail
        .where((t) => t.id.isNotEmpty && existingIds.add(t.id))
        .toList();

    _queue = [...head, ...filtered];
    notifyListeners();
    _persistState(force: true);
  }

  void appendUnqueuedRecommendations(
    String seedVideoId,
    List<Video> recommended,
  ) {
    if (recommended.isEmpty) return;
    _replaceUnqueuedTail(seedVideoId, recommended);
  }

  void addToQueue(Video video) {
    final current = _currentVideo;
    if (current == null) {
      playTrack(video);
      return;
    }
    if (_queue.isEmpty || _currentIndex < 0) {
      _queue = [current];
      _currentIndex = 0;
      _manualQueueCount = 0;
    } else {
      // Ensure we work on a growable copy
      _queue = List<Video>.from(_queue);
    }
    final insertAt = (_currentIndex + 1 + _manualQueueCount).clamp(
      0,
      _queue.length,
    );
    if (insertAt > 0 && _queue[insertAt - 1].id == video.id) {
      return;
    }
    _queue.insert(insertAt, video);
    _manualQueueCount++;
    notifyListeners();
    _persistState(force: true);
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length || index == _currentIndex) return;
    _queue = List<Video>.from(_queue)..removeAt(index);
    if (index < _currentIndex) {
      _currentIndex--;
    } else if (index <= _currentIndex + _manualQueueCount) {
      _manualQueueCount = (_manualQueueCount - 1).clamp(0, _queue.length);
    }
    notifyListeners();
    _persistState(force: true);
  }

  void updateQueueOrder(List<Video> newQueue, {int? currentIndex}) {
    if (newQueue.isEmpty) return;
    final nextIdx = (currentIndex != null &&
            currentIndex >= 0 &&
            currentIndex < newQueue.length)
        ? currentIndex
        : (_currentVideo != null
              ? newQueue.indexWhere((t) => t.id == _currentVideo!.id)
              : _currentIndex);
    final resolvedIdx = nextIdx >= 0 ? nextIdx : _currentIndex;
    final sameLength = newQueue.length == _queue.length;
    var sameOrder = sameLength && resolvedIdx == _currentIndex;
    if (sameOrder) {
      for (var i = 0; i < newQueue.length; i++) {
        if (newQueue[i].id != _queue[i].id) {
          sameOrder = false;
          break;
        }
      }
    }
    if (sameOrder) return;

    _queue = List<Video>.from(newQueue);
    _currentIndex = resolvedIdx;
    notifyListeners();
    _syncNotification();
    _persistState(force: true);
  }

  void playFromQueueIndex(int index) {
    if (index < 0 || index >= _queue.length) return;
    _needsRestoreLoad = false;
    _pendingResumePosition = null;
    if (index > _currentIndex) {
      _manualQueueCount = (_manualQueueCount - (index - _currentIndex)).clamp(
        0,
        _queue.length,
      );
    }
    _currentIndex = index;
    final target = _queue[index];
    _playVideo(target);
  }

  void _playVideo(Video video, {Duration? resumeFrom}) {
    if (video.hasBackgroundAudio) {
      _playNativeAudio(video, resumeFrom: resumeFrom);
    } else {
      _playDesktopWebYoutube(video, resumeFrom: resumeFrom);
    }
  }

  Future<void> _playNativeAudio(
    Video video, {
    String? overrideAudioUrl,
    Duration? resumeFrom,
    bool incrementGen = true,
  }) async {
    _usingNativeAudio = true;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _bgChannel.invokeMethod<void>('stop');
      } catch (_) {}
    }

    if (incrementGen) {
      _playbackGeneration++;
    }
    _lastEndedGeneration = -1;
    _isPollingWeb = false;
    _seekingTo = null;
    _seekLockUntil = DateTime.fromMillisecondsSinceEpoch(0);
    _currentVideo = video;
    if (resumeFrom != null && resumeFrom > Duration.zero) {
      _pendingResumePosition = resumeFrom;
      _position = resumeFrom;
    } else {
      _position = Duration.zero;
    }
    _duration = Duration.zero;
    _errorCode = null;
    _desiredPlaying = true;
    _isPlaying = true;
    _isBuffering = true;
    _lastProgressAt = DateTime.now();
    _stallRecoveryStage = 0;
    _playPauseLockUntil = DateTime.now().add(const Duration(milliseconds: 900));
    notifyListeners();
    _persistState(force: true);

    _ensureAudioPlayer();
    final player = _audioPlayer!;
    try {
      final loadedDur = await player.setAudioSource(
        ja.AudioSource.uri(
          Uri.parse(overrideAudioUrl ?? video.audioUrl!),
          tag: MediaItem(
            id: video.id,
            album: _queueTitle,
            title: video.title,
            artist: video.artist,
            artUri: Uri.tryParse(video.resolvedArtworkUrl),
          ),
        ),
        initialPosition: _pendingResumePosition,
      );
      _pendingResumePosition = null;
      if (loadedDur != null && loadedDur > Duration.zero) {
        _duration = loadedDur;
      }
      _isBuffering = false;
      notifyListeners();
      _addDebugLog(
        'Playing ${video.id} (dur=${loadedDur?.inSeconds ?? _duration.inSeconds}s)',
      );
      await player.play();
    } catch (e) {
      _addDebugLog('Audio playback error for ${video.id}: $e');
      _isBuffering = false;
      _isPlaying = false;
      _desiredPlaying = false;
      _errorCode = 150;
      notifyListeners();
    }
  }

  Future<void> _playDesktopWebYoutube(
    Video video, {
    Duration? resumeFrom,
  }) async {
    _usingNativeAudio = false;
    _audioPlayer?.pause();

    _playbackGeneration++;
    _lastEndedGeneration = -1;
    _isPollingWeb = false;
    _seekingTo = null;
    _seekLockUntil = DateTime.fromMillisecondsSinceEpoch(0);
    _currentVideo = video;
    _position = resumeFrom ?? Duration.zero;
    _lastKnownPosition = resumeFrom ?? Duration.zero;
    _duration = resumeFrom != null ? _duration : Duration.zero;
    _pendingResumePosition = (resumeFrom != null && resumeFrom > Duration.zero)
        ? resumeFrom
        : null;
    _errorCode = null;
    _desiredPlaying = true;
    _isPlaying = true;
    _isBuffering = true;
    _lastProgressAt = DateTime.now();
    _stallRecoveryStage = 0;
    _playPauseLockUntil = DateTime.now().add(
      const Duration(milliseconds: 1200),
    );
    notifyListeners();
    _persistState(force: true);

    _ensureWebTimer();
    final resumeSec = resumeFrom != null ? resumeFrom.inSeconds : 0;
    final url = resumeSec > 0
        ? 'https://www.youtube.com/watch?v=${video.id}&t=${resumeSec}s'
        : 'https://www.youtube.com/watch?v=${video.id}';
    if (_isDesktop) {
      await DesktopBrowserPlayer.instance.loadUrl(url);
      await DesktopBrowserPlayer.instance.setVolume(_volume);
      return;
    }
    try {
      await _bgChannel.invokeMethod<void>('loadUrl', {
        'url': url,
        'title': video.title,
        'artist': video.artist,
        'artwork': video.resolvedArtworkUrl,
      });
      _syncNotification();
    } catch (_) {}
  }

  void next() {
    if (RoomService.instance.inRoom && !RoomService.instance.isOwner) return;
    if (!canNext) return;
    if (_currentIndex < _queue.length - 1) {
      _currentIndex++;
    } else if (isRepeat) {
      _currentIndex = 0;
    } else {
      return;
    }
    if (_manualQueueCount > 0) {
      _manualQueueCount--;
    }
    final target = _queue[_currentIndex];
    _playVideo(target);
  }

  void previous() {
    if (RoomService.instance.inRoom && !RoomService.instance.isOwner) return;
    if (!canPrevious) return;
    if (_currentIndex > 0) {
      _currentIndex--;
    } else if (isRepeat) {
      _currentIndex = _queue.length - 1;
    } else {
      return;
    }
    final target = _queue[_currentIndex];
    _playVideo(target);
  }

  Future<void> togglePlayPause() async {
    if (RoomService.instance.inRoom && !RoomService.instance.isOwner) {
      if (_isPlaying) {
        RoomService.instance.setListenerPaused(true);
        await setPlaying(false);
      } else {
        await RoomService.instance.resumeListenerAtRoomPosition();
      }
      return;
    }

    if (_needsRestoreLoad && _currentVideo != null) {
      _needsRestoreLoad = false;
      final resumeAt = _position;
      final video = _currentVideo!;
      _playVideo(video, resumeFrom: resumeAt);
      return;
    }

    await setPlaying(!_isPlaying);
  }

  Future<void> setPlaying(bool playing) async {
    if (RoomService.instance.inRoom &&
        !RoomService.instance.isOwner &&
        !RoomService.instance.isApplyingRemote) {
      if (!playing) {
        RoomService.instance.setListenerPaused(true);
      } else {
        await RoomService.instance.resumeListenerAtRoomPosition();
        return;
      }
    }

    if (_needsRestoreLoad && _currentVideo != null && playing) {
      await togglePlayPause();
      return;
    }

    _playPauseLockUntil = DateTime.now().add(const Duration(milliseconds: 700));
    if (_usingNativeAudio && _audioPlayer != null) {
      if (!playing) {
        _desiredPlaying = false;
        _isPlaying = false;
        notifyListeners();
        await _audioPlayer!.pause();
        _persistState(force: true);
      } else {
        _desiredPlaying = true;
        _isPlaying = true;
        notifyListeners();
        await _audioPlayer!.play();
      }
      return;
    }

    if (!playing) {
      _desiredPlaying = false;
      _isPlaying = false;
      notifyListeners();
      _syncNotification();
      await _evalWebJs(
        "var p=document.getElementById('movie_player');if(p&&p.pauseVideo)p.pauseVideo();else{var v=document.querySelector('video');if(v)v.pause();}",
      );
      _persistState(force: true);
    } else {
      _desiredPlaying = true;
      _isPlaying = true;
      notifyListeners();
      _syncNotification();
      await _evalWebJs(
        "var p=document.getElementById('movie_player');if(p&&p.playVideo)p.playVideo();else{var v=document.querySelector('video');if(v)v.play();}",
      );
    }
  }

  Future<void> stop() async {
    _resetListenTracking();
    _playbackGeneration++;
    _desiredPlaying = false;
    _isPlaying = false;
    _isBuffering = false;
    _currentVideo = null;
    _queue = [];
    _currentIndex = -1;
    _manualQueueCount = 0;
    _position = Duration.zero;
    _duration = Duration.zero;
    notifyListeners();
    _syncNotification();

    if (_usingNativeAudio && _audioPlayer != null) {
      try {
        await _audioPlayer!.stop();
      } catch (_) {}
    } else {
      await _evalWebJs(
        "var p=document.getElementById('movie_player');if(p&&p.stopVideo)p.stopVideo();else if(p&&p.pauseVideo)p.pauseVideo();var v=document.querySelector('video');if(v)v.pause();",
      );
    }
    _persistState(force: true);
  }

  Future<void> seekTo(Duration target) async {
    final clamped = _duration > Duration.zero && target > _duration
        ? _duration
        : (target < Duration.zero ? Duration.zero : target);
    _seekLockUntil = DateTime.now().add(const Duration(seconds: 3));
    _playPauseLockUntil = DateTime.now().add(const Duration(seconds: 3));
    _seekingTo = clamped;
    _position = clamped;
    _lastKnownPosition = clamped;
    _isBuffering = true;
    notifyListeners();
    _syncNotification();
    _persistState(force: true);
    if (_needsRestoreLoad) {
      _pendingResumePosition = clamped;
      return;
    }

    if (_usingNativeAudio && _audioPlayer != null) {
      await _audioPlayer!.seek(clamped);
      return;
    }

    final seconds = clamped.inMilliseconds / 1000.0;
    await _evalWebJs(
      "var p=document.getElementById('movie_player');if(p&&p.seekTo){p.seekTo($seconds,true);${_desiredPlaying ? 'if(p.playVideo)p.playVideo();' : ''}}else{var v=document.querySelector('video');if(v){v.currentTime=$seconds;${_desiredPlaying ? 'if(v.paused)v.play().catch(function(){});' : ''}}}",
    );
    Future.delayed(const Duration(milliseconds: 150), _pollWebVideo);
  }

  void resetSmartShuffleToOff() {
    if (_shuffleMode != ShuffleMode.smart) return;
    _shuffleMode = ShuffleMode.off;
    _savedUnqueuedTail = null;
    _savedUnqueuedSeedId = null;
    notifyListeners();
  }

  Future<void> setVolume(double value) async {
    final next = value.clamp(0.0, 1.0);
    if (_volume == next) return;
    _volume = next;
    notifyListeners();
    try {
      if (_isDesktop && !_usingNativeAudio) {
        await DesktopBrowserPlayer.instance.setVolume(next);
      } else {
        await _audioPlayer?.setVolume(next);
      }
    } catch (_) {}
  }

  void toggleShuffle() {
    final prev = _shuffleMode;
    if (RoomService.instance.inRoom) {
      _shuffleMode = _shuffleMode == ShuffleMode.shuffle
          ? ShuffleMode.off
          : ShuffleMode.shuffle;
    } else {
      _shuffleMode = switch (_shuffleMode) {
        ShuffleMode.off => ShuffleMode.shuffle,
        ShuffleMode.shuffle => ShuffleMode.smart,
        ShuffleMode.smart => ShuffleMode.off,
      };
    }
    notifyListeners();

    if (_shuffleMode == ShuffleMode.shuffle) {
      _applyNormalShuffleForCurrent();
    } else if (_shuffleMode == ShuffleMode.smart) {
      _applySmartShuffleForCurrent();
    } else if (prev == ShuffleMode.smart || prev == ShuffleMode.shuffle) {
      _restoreFromShuffle();
    }
  }

  void _saveUnqueuedTailIfNeeded(Video current) {
    if (_savedUnqueuedSeedId == current.id) return;
    final keepEnd = (_currentIndex + 1 + _manualQueueCount).clamp(
      0,
      _queue.length,
    );
    _savedUnqueuedTail = keepEnd < _queue.length
        ? List<Video>.from(_queue.sublist(keepEnd))
        : const [];
    _savedUnqueuedSeedId = current.id;
  }

  void _applyNormalShuffleForCurrent() {
    final current = _currentVideo;
    if (current == null || _currentIndex < 0) return;
    _saveUnqueuedTailIfNeeded(current);

    final keepEnd = (_currentIndex + 1 + _manualQueueCount).clamp(
      0,
      _queue.length,
    );
    if (keepEnd >= _queue.length - 1) return;

    final shuffledTail = List<Video>.from(_queue.sublist(keepEnd))
      ..shuffle(Random());
    if (RoomService.instance.inRoom && RoomService.instance.isOwner) {
      RoomService.instance.ownerAppendRecommendations(current.id, shuffledTail);
    } else if (!RoomService.instance.inRoom) {
      _replaceUnqueuedTail(current.id, shuffledTail);
    }
  }

  Future<void> _applySmartShuffleForCurrent() async {
    final current = _currentVideo;
    if (current == null || _currentIndex < 0) return;
    _saveUnqueuedTailIfNeeded(current);

    _loadingSmartShuffle = true;
    notifyListeners();
    try {
      final recommended = await fetchRelatedTracks(current.id);
      if (_shuffleMode != ShuffleMode.smart ||
          _currentVideo?.id != current.id ||
          recommended.isEmpty) {
        return;
      }
      if (RoomService.instance.inRoom && RoomService.instance.isOwner) {
        await RoomService.instance.ownerAppendRecommendations(
          current.id,
          recommended,
        );
      } else if (!RoomService.instance.inRoom) {
        _replaceUnqueuedTail(current.id, recommended);
      }
    } finally {
      _loadingSmartShuffle = false;
      notifyListeners();
    }
  }

  void _restoreFromShuffle() {
    final current = _currentVideo;
    final saved = _savedUnqueuedTail;
    final seedId = _savedUnqueuedSeedId;
    _savedUnqueuedTail = null;
    _savedUnqueuedSeedId = null;
    if (current == null || saved == null || seedId != current.id) return;

    if (RoomService.instance.inRoom && RoomService.instance.isOwner) {
      RoomService.instance.ownerAppendRecommendations(current.id, saved);
    } else if (!RoomService.instance.inRoom) {
      _replaceUnqueuedTail(current.id, saved);
    }
  }

  void toggleRepeat() {
    _repeatMode = switch (_repeatMode) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    if (_usingNativeAudio && _audioPlayer != null) {
      _audioPlayer!.setLoopMode(
        _repeatMode == RepeatMode.one ? ja.LoopMode.one : ja.LoopMode.off,
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _webTimer?.cancel();
    _audioStateSub?.cancel();
    _audioPosSub?.cancel();
    _audioDurSub?.cancel();
    _audioPlayer?.dispose();
    if (_isDesktop) {
      DesktopBrowserPlayer.instance.dispose();
    }
    super.dispose();
  }
}
