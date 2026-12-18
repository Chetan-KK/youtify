import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_models.dart';

class RecentSearchesService extends ChangeNotifier {
  RecentSearchesService._();
  static final instance = RecentSearchesService._();

  static const _storageKey = 'youtify_recent_search_songs_v1';
  static const _queryStorageKey = 'youtify_recent_search_queries_v1';
  static const _maxItems = 20;

  final List<Video> _items = [];
  final List<String> _queries = [];

  List<Video> get items => List.unmodifiable(_items);
  List<String> get queries => List.unmodifiable(_queries);

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _items
            ..clear()
            ..addAll(
              decoded
                  .whereType<Map<String, dynamic>>()
                  .map(Video.fromJson)
                  .where((v) => v.id.isNotEmpty),
            );
        }
      }
      final rawQueries = prefs.getString(_queryStorageKey);
      if (rawQueries != null && rawQueries.isNotEmpty) {
        final decodedQueries = jsonDecode(rawQueries);
        if (decodedQueries is List) {
          _queries
            ..clear()
            ..addAll(
              decodedQueries
                  .map((e) => e.toString().trim())
                  .where((q) => q.isNotEmpty)
                  .take(_maxItems),
            );
        }
      }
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

  Future<void> addQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || trimmed.startsWith('http')) return;
    final lower = trimmed.toLowerCase();
    _queries.removeWhere((q) => q.toLowerCase() == lower);
    _queries.insert(0, trimmed);
    if (_queries.length > _maxItems) {
      _queries.removeRange(_maxItems, _queries.length);
    }
    notifyListeners();
    await _persistQueries();
  }

  Future<void> removeQuery(String query) async {
    final lower = query.trim().toLowerCase();
    _queries.removeWhere((q) => q.toLowerCase() == lower);
    notifyListeners();
    await _persistQueries();
  }

  Future<void> clearQueries() async {
    _queries.clear();
    notifyListeners();
    await _persistQueries();
  }

  Future<void> _persistQueries() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_queryStorageKey, jsonEncode(_queries));
    } catch (_) {}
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
