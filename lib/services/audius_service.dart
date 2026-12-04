import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/media_models.dart';

class AudiusService {
  AudiusService._();
  static final instance = AudiusService._();

  static const _host = 'https://api.audius.co/v1';
  static const _appName = 'Youtify';

  Video _mapTrack(Map<String, dynamic> item) {
    final id = item['id'] as String? ?? '';
    final artwork = item['artwork'] as Map<String, dynamic>?;
    final user = item['user'] as Map<String, dynamic>?;
    final durationSec = (item['duration'] as num?)?.toInt() ?? 0;
    final mins = durationSec ~/ 60;
    final secs = (durationSec % 60).toString().padLeft(2, '0');
    return Video(
      id: id,
      title: item['title'] as String? ?? 'Untitled Track',
      artist: user?['name'] as String? ?? 'Artist',
      views: 'Background audio',
      duration: durationSec > 0 ? '$mins:$secs' : '',
      audioUrl: '$_host/tracks/$id/stream?app_name=$_appName',
      artworkUrl:
          (artwork?['480x480'] ?? artwork?['150x150'] ?? artwork?['1000x1000'])
              as String?,
    );
  }

  MusicAlbum _mapPlaylist(Map<String, dynamic> item) {
    final id = item['id'] as String? ?? '';
    final artwork = item['artwork'] as Map<String, dynamic>?;
    final user = item['user'] as Map<String, dynamic>?;
    return MusicAlbum(
      playlistId: id,
      title: item['playlist_name'] as String? ?? 'Playlist',
      artist: user?['name'] as String? ?? 'Audius',
      coverVideoId: id,
      coverUrl:
          (artwork?['480x480'] ?? artwork?['150x150'] ?? artwork?['1000x1000'])
              as String?,
    );
  }

  Future<List<Video>> trendingTracks({int limit = 24}) async {
    final uri = Uri.parse(
      '$_host/tracks/trending?limit=$limit&app_name=$_appName',
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw Exception('Could not load trending tracks.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['data'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(_mapTrack)
        .where((t) => t.id.isNotEmpty)
        .toList();
  }

  Future<List<MusicAlbum>> trendingPlaylists({int limit = 10}) async {
    final uri = Uri.parse(
      '$_host/playlists/trending?limit=$limit&app_name=$_appName',
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw Exception('Could not load trending playlists.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['data'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(_mapPlaylist)
        .where((p) => p.playlistId.isNotEmpty)
        .toList();
  }

  Future<List<Video>> playlistTracks(String playlistId) async {
    final uri = Uri.parse(
      '$_host/playlists/$playlistId/tracks?app_name=$_appName',
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw Exception('Could not load playlist songs.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['data'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(_mapTrack)
        .where((t) => t.id.isNotEmpty)
        .toList();
  }

  Future<({List<Video> tracks, List<MusicAlbum> playlists})> search(
    String query,
  ) async {
    final encoded = Uri.encodeQueryComponent(query.trim());
    final tracksUri = Uri.parse(
      '$_host/tracks/search?query=$encoded&app_name=$_appName',
    );
    final playlistsUri = Uri.parse(
      '$_host/playlists/search?query=$encoded&app_name=$_appName',
    );
    final responses = await Future.wait([
      http.get(tracksUri).timeout(const Duration(seconds: 12)),
      http.get(playlistsUri).timeout(const Duration(seconds: 12)),
    ]);

    final tracks = <Video>[];
    if (responses[0].statusCode == 200) {
      final data = jsonDecode(responses[0].body) as Map<String, dynamic>;
      tracks.addAll(
        (data['data'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(_mapTrack)
            .where((t) => t.id.isNotEmpty),
      );
    }

    final playlists = <MusicAlbum>[];
    if (responses[1].statusCode == 200) {
      final data = jsonDecode(responses[1].body) as Map<String, dynamic>;
      playlists.addAll(
        (data['data'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(_mapPlaylist)
            .where((p) => p.playlistId.isNotEmpty),
      );
    }

    return (tracks: tracks, playlists: playlists);
  }
}
