import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_models.dart';
import 'auth_service.dart';

class LikedPlaylistsService extends ChangeNotifier {
  LikedPlaylistsService._();
  static final instance = LikedPlaylistsService._();

  static const _storagePrefix = 'youtify_liked_playlists_v1_';

  String get _storageKey =>
      '$_storagePrefix${AuthService.instance.currentUser?.id ?? 'guest'}';

  final List<MusicAlbum> _items = [];
  bool _loading = false;
  String? _lastSyncedUserId;

  List<MusicAlbum> get items => List.unmodifiable(_items);
  bool get isLoading => _loading;

  bool isLiked(String playlistId) =>
      _items.any((item) => item.playlistId == playlistId);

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
              .map(MusicAlbum.fromJson)
              .where((a) => a.playlistId.isNotEmpty),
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
        jsonEncode(_items.map((a) => a.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _syncFromServer() async {
    final token = AuthService.instance.token;
    if (token == null) return;
    _loading = true;
    notifyListeners();
    try {
      final response = await http
          .get(
            Uri.parse('${AuthService.instance.apiBaseUrl}/favorites/playlists'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final serverItems = (data['playlists'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(MusicAlbum.fromJson)
            .where((a) => a.playlistId.isNotEmpty)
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

  Future<void> toggle(MusicAlbum album) async {
    final exists = isLiked(album.playlistId);
    if (exists) {
      _items.removeWhere((item) => item.playlistId == album.playlistId);
    } else {
      _items.insert(0, album);
    }
    notifyListeners();
    await _saveLocal();

    final token = AuthService.instance.token;
    if (token == null) return;
    try {
      final base = AuthService.instance.apiBaseUrl;
      if (exists) {
        await http
            .delete(
              Uri.parse('$base/favorites/playlists/${album.playlistId}'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 10));
      } else {
        await http
            .post(
              Uri.parse('$base/favorites/playlists'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode(album.toJson()),
            )
            .timeout(const Duration(seconds: 10));
      }
    } catch (_) {}
  }
}
