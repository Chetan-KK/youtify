import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_service.dart';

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
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) return;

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
        final uri = Uri.parse('$base/youtube/availability/videos')
            .replace(queryParameters: {'ids': batch.join(',')});
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) continue;
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final unavailable = (data['unavailableIds'] as List? ?? [])
            .whereType<String>()
            .toSet();
        for (final id in batch) {
          if (unavailable.contains(id)) {
            if (_unavailableVideos.add(id)) changed = true;
          } else {
            if (_unavailableVideos.remove(id)) changed = true;
          }
        }
      } catch (_) {}
    }
    if (changed) notifyListeners();
  }

  Future<void> checkPlaylists(Iterable<String> playlistIds) async {
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) return;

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
        final uri = Uri.parse('$base/youtube/availability/playlists')
            .replace(queryParameters: {'ids': batch.join(',')});
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) continue;
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final unavailable = (data['unavailableIds'] as List? ?? [])
            .whereType<String>()
            .toSet();
        for (final id in batch) {
          if (unavailable.contains(id)) {
            if (_unavailablePlaylists.add(id)) changed = true;
          } else {
            if (_unavailablePlaylists.remove(id)) changed = true;
          }
        }
      } catch (_) {}
    }
    if (changed) notifyListeners();
  }
}
