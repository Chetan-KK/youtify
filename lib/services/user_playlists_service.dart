import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_models.dart';
import 'auth_service.dart';

class UserPlaylist {
  const UserPlaylist({
    required this.id,
    required this.name,
    this.isPublic = true,
    this.tracks = const [],
  });

  final String id;
  final String name;
  final bool isPublic;
  final List<Video> tracks;

  String? get coverVideoId => tracks.isNotEmpty ? tracks.first.id : null;
  String? get coverUrl =>
      tracks.isNotEmpty ? tracks.first.resolvedArtworkUrl : null;

  UserPlaylist copyWith({String? name, bool? isPublic, List<Video>? tracks}) =>
      UserPlaylist(
        id: id,
        name: name ?? this.name,
        isPublic: isPublic ?? this.isPublic,
        tracks: tracks ?? this.tracks,
      );

  factory UserPlaylist.fromJson(Map<String, dynamic> json) => UserPlaylist(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'My Playlist',
    isPublic: json['isPublic'] as bool? ?? true,
    tracks: (json['tracks'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Video.fromJson)
        .where((v) => v.id.isNotEmpty)
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isPublic': isPublic,
    'tracks': tracks.map((t) => t.toJson()).toList(),
  };
}

class UserPlaylistsService extends ChangeNotifier {
  UserPlaylistsService._();
  static final instance = UserPlaylistsService._();

  static const _storagePrefix = 'youtify_user_playlists_v1_';

  String get _storageKey =>
      '$_storagePrefix${AuthService.instance.currentUser?.id ?? 'guest'}';

  final List<UserPlaylist> _items = [];
  bool _loading = false;
  String? _lastSyncedUserId;

  List<UserPlaylist> get items => List.unmodifiable(_items);
  bool get isLoading => _loading;

  UserPlaylist? byId(String id) => _items.where((p) => p.id == id).firstOrNull;

  bool containsTrack(String playlistId, String videoId) =>
      byId(playlistId)?.tracks.any((t) => t.id == videoId) ?? false;

  Future<void> init() async {
    _lastSyncedUserId = AuthService.instance.currentUser?.id;
    await _loadLocal();
    AuthService.instance.addListener(_onAuthChanged);
    unawaited(_syncFromServer());
  }

  Future<void> _onAuthChanged() async {
    final userId = AuthService.instance.currentUser?.id;
    if (userId != _lastSyncedUserId) {
      _lastSyncedUserId = userId;
      _items.clear();
      notifyListeners();
      await _loadLocal();
      if (userId != null) {
        await _syncFromServer();
      }
    }
  }

  Future<void> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      _items.clear();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List;
        _items.addAll(
          decoded
              .whereType<Map<String, dynamic>>()
              .map(UserPlaylist.fromJson)
              .where((p) => p.id.isNotEmpty),
        );
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_items.map((p) => p.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _syncFromServer() async {
    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (token == null || base.isEmpty) return;
    _loading = true;
    notifyListeners();
    try {
      final response = await http
          .get(
            Uri.parse('$base/playlists'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final serverItems = (data['playlists'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(UserPlaylist.fromJson)
            .where((p) => p.id.isNotEmpty)
            .toList();
        _items
          ..clear()
          ..addAll(serverItems);
        await _saveLocal();
      }
    } catch (_) {
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<UserPlaylist> createPlaylist(
    String name, {
    bool isPublic = false,
    Video? initialTrack,
  }) async {
    final trimmed = name.trim();
    var created = UserPlaylist(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
      isPublic: isPublic,
      tracks: initialTrack != null ? [initialTrack] : const [],
    );

    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (token != null && base.isNotEmpty) {
      try {
        final response = await http
            .post(
              Uri.parse('$base/playlists'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({'name': trimmed, 'isPublic': isPublic}),
            )
            .timeout(const Duration(seconds: 10));
        if (response.statusCode == 201) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final serverPl = UserPlaylist.fromJson(
            data['playlist'] as Map<String, dynamic>,
          );
          created = serverPl.copyWith(
            tracks: initialTrack != null ? [initialTrack] : serverPl.tracks,
          );
          if (initialTrack != null) {
            await http
                .post(
                  Uri.parse('$base/playlists/${created.id}/tracks'),
                  headers: {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer $token',
                  },
                  body: jsonEncode(initialTrack.toJson()),
                )
                .timeout(const Duration(seconds: 10));
          }
        }
      } catch (_) {}
    }

    _items.insert(0, created);
    notifyListeners();
    await _saveLocal();
    return created;
  }

  Future<UserPlaylist> createPlaylistWithTracks(
    String name, {
    required List<Video> tracks,
    bool isPublic = false,
    void Function(int saved, int total)? onBatchProgress,
  }) async {
    final trimmed = name.trim().isEmpty ? 'Imported Playlist' : name.trim();
    final uniqueTracks = <Video>[];
    final seen = <String>{};
    for (final t in tracks) {
      if (t.id.isNotEmpty && seen.add(t.id)) {
        uniqueTracks.add(t);
      }
    }

    var created = UserPlaylist(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
      isPublic: isPublic,
      tracks: uniqueTracks,
    );

    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (token != null && base.isNotEmpty) {
      try {
        const batchSize = 50;
        final firstBatch = uniqueTracks.take(batchSize).toList();
        final response = await http
            .post(
              Uri.parse('$base/playlists'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'name': trimmed,
                'isPublic': isPublic,
                'tracks': firstBatch.map((t) => t.toJson()).toList(),
              }),
            )
            .timeout(const Duration(seconds: 20));
        if (response.statusCode == 201) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          created = UserPlaylist.fromJson(
            data['playlist'] as Map<String, dynamic>,
          );
          onBatchProgress?.call(firstBatch.length, uniqueTracks.length);

          for (var i = batchSize; i < uniqueTracks.length; i += batchSize) {
            final end = (i + batchSize < uniqueTracks.length)
                ? i + batchSize
                : uniqueTracks.length;
            final chunk = uniqueTracks.sublist(i, end);
            final batchResp = await http
                .post(
                  Uri.parse('$base/playlists/${created.id}/tracks/batch'),
                  headers: {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer $token',
                  },
                  body: jsonEncode({
                    'tracks': chunk.map((t) => t.toJson()).toList(),
                  }),
                )
                .timeout(const Duration(seconds: 20));
            if (batchResp.statusCode == 200) {
              final batchData =
                  jsonDecode(batchResp.body) as Map<String, dynamic>;
              created = UserPlaylist.fromJson(
                batchData['playlist'] as Map<String, dynamic>,
              );
            }
            onBatchProgress?.call(end, uniqueTracks.length);
          }
        }
      } catch (_) {}
    }

    _items.insert(0, created);
    notifyListeners();
    await _saveLocal();
    return created;
  }

  Future<void> updatePlaylist(
    String playlistId, {
    String? name,
    bool? isPublic,
  }) async {
    final idx = _items.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    _items[idx] = _items[idx].copyWith(name: name?.trim(), isPublic: isPublic);
    notifyListeners();
    await _saveLocal();

    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (token == null || base.isEmpty) return;
    try {
      await http
          .patch(
            Uri.parse('$base/playlists/$playlistId'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              if (name != null) 'name': name.trim(),
              'isPublic': ?isPublic,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  Future<void> deletePlaylist(String playlistId) async {
    _items.removeWhere((p) => p.id == playlistId);
    notifyListeners();
    await _saveLocal();

    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (token == null || base.isEmpty) return;
    try {
      await http
          .delete(
            Uri.parse('$base/playlists/$playlistId'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  Future<bool> addTrack(String playlistId, Video track) async {
    final idx = _items.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return false;
    final existing = _items[idx];
    if (existing.tracks.any((t) => t.id == track.id)) {
      return false;
    }
    _items[idx] = existing.copyWith(tracks: [...existing.tracks, track]);
    notifyListeners();
    await _saveLocal();

    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (token != null && base.isNotEmpty) {
      try {
        await http
            .post(
              Uri.parse('$base/playlists/$playlistId/tracks'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode(track.toJson()),
            )
            .timeout(const Duration(seconds: 10));
      } catch (_) {}
    }
    return true;
  }

  Future<void> removeTrack(String playlistId, String videoId) async {
    final idx = _items.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final existing = _items[idx];
    _items[idx] = existing.copyWith(
      tracks: existing.tracks.where((t) => t.id != videoId).toList(),
    );
    notifyListeners();
    await _saveLocal();

    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (token != null && base.isNotEmpty) {
      try {
        await http
            .delete(
              Uri.parse('$base/playlists/$playlistId/tracks/$videoId'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 10));
      } catch (_) {}
    }
  }
}
