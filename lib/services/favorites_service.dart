import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_models.dart';
import 'auth_service.dart';

class FavoritesService extends ChangeNotifier {
  FavoritesService._();
  static final instance = FavoritesService._();

  static const _localKey = 'youtify_favorites_v1';

  final List<Video> _items = [];
  bool _loading = false;
  String? _lastSyncedUserId;

  List<Video> get items => List.unmodifiable(_items);
  Set<String> get ids => _items.map((v) => v.id).toSet();
  bool get isLoading => _loading;

  bool isFavorite(String videoId) => _items.any((v) => v.id == videoId);

  String get _baseUrl {
    final configured = dotenv.env['AUTH_API_URL']?.trim();
    if (configured != null && configured.isNotEmpty) {
      return configured.replaceAll(RegExp(r'/$'), '');
    }
    return 'https://youtify-server.vercel.app';
  }

  Future<void> init() async {
    await _loadLocal();
    AuthService.instance.addListener(_onAuthChanged);
    await _syncFromServer();
  }

  void _onAuthChanged() {
    final userId = AuthService.instance.currentUser?.id;
    if (userId != _lastSyncedUserId) {
      _lastSyncedUserId = userId;
      if (userId != null) {
        _syncFromServer();
      } else {
        _loadLocal();
      }
    }
  }

  Future<void> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List;
        _items
          ..clear()
          ..addAll(
            decoded.whereType<Map<String, dynamic>>().map(Video.fromJson),
          );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _saveLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _localKey,
        jsonEncode(_items.map((v) => v.toJson()).toList()),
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
            Uri.parse('$_baseUrl/favorites'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final serverItems = (data['favorites'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(Video.fromJson)
            .toList();
        _items
          ..clear()
          ..addAll(serverItems);
        await _saveLocal();
      }
    } catch (_) {
      // Keep local cached favorites if offline.
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> toggle(Video video) async {
    final exists = isFavorite(video.id);
    if (exists) {
      _items.removeWhere((v) => v.id == video.id);
    } else {
      _items.insert(0, video);
    }
    notifyListeners();
    await _saveLocal();

    final token = AuthService.instance.token;
    if (token == null) return;
    try {
      if (exists) {
        await http
            .delete(
              Uri.parse('$_baseUrl/favorites/${video.id}'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 10));
      } else {
        await http
            .post(
              Uri.parse('$_baseUrl/favorites'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode(video.toJson()),
            )
            .timeout(const Duration(seconds: 10));
      }
    } catch (_) {
      // Local state remains updated; server sync can retry later.
    }
  }
}
