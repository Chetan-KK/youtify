import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/media_models.dart';

class LyricLine {
  const LyricLine({required this.time, required this.text});

  final Duration time;
  final String text;
}

class LyricsData {
  const LyricsData({
    required this.lines,
    required this.isSynced,
    required this.source,
  });

  final List<LyricLine> lines;
  final bool isSynced;
  final String source;

  bool get isEmpty => lines.isEmpty;
}

class LyricsService {
  LyricsService._();
  static final instance = LyricsService._();

  final Map<String, LyricsData> _cache = {};
  final Map<String, Future<LyricsData?>> _inflight = {};

  LyricsData? cached(String videoId) => _cache[videoId];

  String _cleanTitle(String raw) {
    return raw
        .replaceAll(
          RegExp(
            r'\s*[\(\[]\s*(?:official\s*(?:music\s*)?video|official\s*audio|lyric\s*video|lyrics|audio|hd|4k|full\s*video|video\s*song|remastered(?:\s+\d{4})?)\s*[\)\]]',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s*\|\s*.*$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _cleanArtist(String raw) {
    return raw
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .replaceAll(RegExp(r'VEVO$', caseSensitive: false), '')
        .split(RegExp(r',|&|feat\.|ft\.|x\s+', caseSensitive: false))
        .first
        .trim();
  }

  Future<LyricsData?> getLyrics(Video video, {int durationSeconds = 0}) {
    final existing = _cache[video.id];
    if (existing != null) return Future.value(existing);
    final pending = _inflight[video.id];
    if (pending != null) return pending;

    final future = _fetchLyrics(
      video,
      durationSeconds: durationSeconds,
    ).whenComplete(() {
      _inflight.remove(video.id);
    });
    _inflight[video.id] = future;
    return future;
  }

  Future<LyricsData?> _fetchLyrics(
    Video video, {
    int durationSeconds = 0,
  }) async {
    final title = _cleanTitle(video.title);
    final artist = _cleanArtist(video.artist);
    if (title.isEmpty) return null;

    try {
      // 1. Exact match via LRCLIB /api/get
      final getUri = Uri.https('lrclib.net', '/api/get', {
        'track_name': title,
        if (artist.isNotEmpty) 'artist_name': artist,
        if (durationSeconds > 0) 'duration': durationSeconds.toString(),
      });
      final res = await http
          .get(getUri, headers: const {'User-Agent': 'Youtify/1.0'})
          .timeout(const Duration(seconds: 7));
      if (res.statusCode == 200) {
        final parsed = _parseLrclibItem(
          jsonDecode(res.body) as Map<String, dynamic>,
        );
        if (parsed != null) {
          _cache[video.id] = parsed;
          return parsed;
        }
      }

      // 2. Fallback search via LRCLIB /api/search
      final query = artist.isNotEmpty ? '$title $artist' : title;
      final searchUri = Uri.https('lrclib.net', '/api/search', {'q': query});
      final sRes = await http
          .get(searchUri, headers: const {'User-Agent': 'Youtify/1.0'})
          .timeout(const Duration(seconds: 7));
      if (sRes.statusCode == 200) {
        final list = jsonDecode(sRes.body);
        if (list is List) {
          for (final item in list.whereType<Map<String, dynamic>>()) {
            final parsed = _parseLrclibItem(item);
            if (parsed != null && parsed.isSynced) {
              _cache[video.id] = parsed;
              return parsed;
            }
          }
          for (final item in list.whereType<Map<String, dynamic>>()) {
            final parsed = _parseLrclibItem(item);
            if (parsed != null) {
              _cache[video.id] = parsed;
              return parsed;
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  LyricsData? _parseLrclibItem(Map<String, dynamic> item) {
    final syncedRaw = (item['syncedLyrics'] as String?)?.trim() ?? '';
    if (syncedRaw.isNotEmpty) {
      final lines = _parseLrc(syncedRaw);
      if (lines.isNotEmpty) {
        return LyricsData(lines: lines, isSynced: true, source: 'LRCLIB');
      }
    }
    final plainRaw = (item['plainLyrics'] as String?)?.trim() ?? '';
    if (plainRaw.isNotEmpty) {
      final lines = plainRaw
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .map((l) => LyricLine(time: Duration.zero, text: l))
          .toList();
      if (lines.isNotEmpty) {
        return LyricsData(lines: lines, isSynced: false, source: 'LRCLIB');
      }
    }
    return null;
  }

  List<LyricLine> _parseLrc(String raw) {
    final regex = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]');
    final result = <LyricLine>[];
    for (final rawLine in raw.split('\n')) {
      final matches = regex.allMatches(rawLine).toList();
      if (matches.isEmpty) continue;
      final text = rawLine.replaceAll(regex, '').trim();
      if (text.isEmpty) continue;
      for (final m in matches) {
        final mins = int.tryParse(m.group(1) ?? '0') ?? 0;
        final secs = int.tryParse(m.group(2) ?? '0') ?? 0;
        final fracStr = (m.group(3) ?? '0').padRight(3, '0').substring(0, 3);
        final millis = int.tryParse(fracStr) ?? 0;
        result.add(
          LyricLine(
            time: Duration(minutes: mins, seconds: secs, milliseconds: millis),
            text: text,
          ),
        );
      }
    }
    result.sort((a, b) => a.time.compareTo(b.time));
    return result;
  }

  static int activeIndex(List<LyricLine> lines, Duration position) {
    if (lines.isEmpty) return -1;
    var active = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].time <= position) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }
}
