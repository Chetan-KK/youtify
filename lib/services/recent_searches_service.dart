import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_models.dart';

class RecentSearchesService extends ChangeNotifier {
  RecentSearchesService._();
  static final instance = RecentSearchesService._();

  static const _storageKey = 'youtify_recent_search_songs_v1';
  static const _maxItems = 20;

  final List<Video> _items = [];

  List<Video> get items => List.unmodifiable(_items);

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      _items
        ..clear()
        ..addAll(
          decoded
              .whereType<Map<String, dynamic>>()
              .map(Video.fromJson)
              .where((v) => v.id.isNotEmpty),
        );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> add(Video video) async {
    if (video.id.isEmpty) return;
    _items.removeWhere((item) => item.id == video.id);
    _items.insert(0, video);
    if (_items.length > _maxItems) {
      _items.removeRange(_maxItems, _items.length);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> remove(String videoId) async {
    _items.removeWhere((item) => item.id == videoId);
    notifyListeners();
    await _persist();
  }

  Future<void> clear() async {
    _items.clear();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_items.map((v) => v.toJson()).toList()),
      );
    } catch (_) {}
  }
}
