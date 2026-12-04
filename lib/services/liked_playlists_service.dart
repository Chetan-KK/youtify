import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_models.dart';

class LikedPlaylistsService extends ChangeNotifier {
  LikedPlaylistsService._();
  static final instance = LikedPlaylistsService._();

  static const _storageKey = 'youtify_liked_playlists_v1';

  final List<MusicAlbum> _items = [];

  List<MusicAlbum> get items => List.unmodifiable(_items);

  bool isLiked(String playlistId) =>
      _items.any((item) => item.playlistId == playlistId);

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List;
        _items
          ..clear()
          ..addAll(
            decoded
                .whereType<Map<String, dynamic>>()
                .map(MusicAlbum.fromJson)
                .where((a) => a.playlistId.isNotEmpty),
          );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> toggle(MusicAlbum album) async {
    if (isLiked(album.playlistId)) {
      _items.removeWhere((item) => item.playlistId == album.playlistId);
    } else {
      _items.insert(0, album);
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_items.map((a) => a.toJson()).toList()),
      );
    } catch (_) {}
  }
}
