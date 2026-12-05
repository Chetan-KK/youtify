import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class AvailabilityService extends ChangeNotifier {
  AvailabilityService._();
  static final instance = AvailabilityService._();

  final Set<String> _unavailableVideos = <String>{};
  final Set<String> _unavailablePlaylists = <String>{};
  final Set<String> _checkedVideos = <String>{};
  final Set<String> _checkedPlaylists = <String>{};

  bool isVideoUnavailable(String videoId) =>
      _unavailableVideos.contains(videoId);

  bool isPlaylistUnavailable(String playlistId) =>
      _unavailablePlaylists.contains(playlistId);

  void markVideoUnavailable(String videoId) {
    if (videoId.isEmpty) return;
    if (_unavailableVideos.add(videoId)) {
      notifyListeners();
    }
  }

  void markPlaylistUnavailable(String playlistId) {
    if (playlistId.isEmpty) return;
    if (_unavailablePlaylists.add(playlistId)) {
      notifyListeners();
    }
  }

  Future<void> checkVideos(Iterable<String> videoIds) async {
    final key = dotenv.env['YOUTUBE_API_KEY']?.trim() ?? '';
    if (key.isEmpty || key == 'YOUR_YOUTUBE_API_KEY') return;

    final pending = videoIds
        .where((id) => id.isNotEmpty && !_checkedVideos.contains(id))
        .toList();
    if (pending.isEmpty) return;

    var changed = false;
    for (var i = 0; i < pending.length; i += 50) {
      final batch = pending.sublist(
        i,
        (i + 50) > pending.length ? pending.length : i + 50,
      );
      _checkedVideos.addAll(batch);
      try {
        final uri = Uri.https('www.googleapis.com', '/youtube/v3/videos', {
          'part': 'status',
          'id': batch.join(','),
          'key': key,
        });
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) continue;
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final items = data['items'] as List? ?? [];
        final availableIds = <String>{};
        for (final item in items.whereType<Map<String, dynamic>>()) {
          final id = item['id'] as String? ?? '';
          final status = item['status'] as Map<String, dynamic>? ?? const {};
          final privacy = status['privacyStatus'] as String? ?? 'public';
          final uploadStatus = status['uploadStatus'] as String? ?? 'processed';
          final embeddable = status['embeddable'] as bool? ?? true;
          final ok =
              id.isNotEmpty &&
              privacy != 'private' &&
              uploadStatus != 'deleted' &&
              uploadStatus != 'rejected' &&
              embeddable;
          if (ok) {
            availableIds.add(id);
          }
        }
        for (final id in batch) {
          if (availableIds.contains(id)) {
            if (_unavailableVideos.remove(id)) changed = true;
          } else {
            if (_unavailableVideos.add(id)) changed = true;
          }
        }
      } catch (_) {}
    }
    if (changed) notifyListeners();
  }

  Future<void> checkPlaylists(Iterable<String> playlistIds) async {
    final key = dotenv.env['YOUTUBE_API_KEY']?.trim() ?? '';
    if (key.isEmpty || key == 'YOUR_YOUTUBE_API_KEY') return;

    final pending = playlistIds
        .where((id) => id.isNotEmpty && !_checkedPlaylists.contains(id))
        .toList();
    if (pending.isEmpty) return;

    var changed = false;
    for (var i = 0; i < pending.length; i += 50) {
      final batch = pending.sublist(
        i,
        (i + 50) > pending.length ? pending.length : i + 50,
      );
      _checkedPlaylists.addAll(batch);
      try {
        final uri = Uri.https('www.googleapis.com', '/youtube/v3/playlists', {
          'part': 'status',
          'id': batch.join(','),
          'key': key,
        });
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) continue;
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final items = data['items'] as List? ?? [];
        final availableIds = <String>{};
        for (final item in items.whereType<Map<String, dynamic>>()) {
          final id = item['id'] as String? ?? '';
          final status = item['status'] as Map<String, dynamic>? ?? const {};
          final privacy = status['privacyStatus'] as String? ?? 'public';
          if (id.isNotEmpty && privacy != 'private') {
            availableIds.add(id);
          }
        }
        for (final id in batch) {
          if (availableIds.contains(id)) {
            if (_unavailablePlaylists.remove(id)) changed = true;
          } else {
            if (_unavailablePlaylists.add(id)) changed = true;
          }
        }
      } catch (_) {}
    }
    if (changed) notifyListeners();
  }
}
