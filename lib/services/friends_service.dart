import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_service.dart';

class FriendUser {
  const FriendUser({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.friendshipId,
    this.relationStatus = 'none',
  });

  final String id;
  final String name;
  final String? avatarUrl;
  final String? friendshipId;
  final String relationStatus;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory FriendUser.fromJson(Map<String, dynamic> json) => FriendUser(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'User',
    avatarUrl: json['avatarUrl'] as String?,
    friendshipId: json['friendshipId'] as String?,
    relationStatus: json['relationStatus'] as String? ?? 'none',
  );
}

class FriendRequestItem {
  const FriendRequestItem({
    required this.id,
    required this.user,
    this.createdAt,
  });

  final String id;
  final FriendUser user;
  final DateTime? createdAt;

  factory FriendRequestItem.fromJson(Map<String, dynamic> json) =>
      FriendRequestItem(
        id: json['id'] as String? ?? '',
        user: FriendUser.fromJson(
          json['user'] as Map<String, dynamic>? ?? const {},
        ),
        createdAt: json['createdAt'] is String
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );
}

class FriendsService extends ChangeNotifier {
  FriendsService._() {
    AuthService.instance.addListener(_onAuthChanged);
  }
  static final instance = FriendsService._();

  final List<FriendUser> _friends = [];
  final List<FriendRequestItem> _incomingRequests = [];
  final List<FriendRequestItem> _outgoingRequests = [];
  bool _loading = false;
  String? _lastUserId;

  List<FriendUser> get friends => List.unmodifiable(_friends);
  List<FriendRequestItem> get incomingRequests =>
      List.unmodifiable(_incomingRequests);
  List<FriendRequestItem> get outgoingRequests =>
      List.unmodifiable(_outgoingRequests);
  bool get isLoading => _loading;

  void _onAuthChanged() {
    final userId = AuthService.instance.currentUser?.id;
    if (userId != _lastUserId) {
      _lastUserId = userId;
      if (userId == null) {
        _friends.clear();
        _incomingRequests.clear();
        _outgoingRequests.clear();
        notifyListeners();
      } else {
        load();
      }
    }
  }

  String get _baseUrl => AuthService.instance.apiBaseUrl;

  Map<String, String>? get _authHeaders {
    final token = AuthService.instance.token;
    if (token == null || _baseUrl.isEmpty) return null;
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<void> load() async {
    final headers = _authHeaders;
    if (headers == null) return;
    _loading = true;
    notifyListeners();
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/friends'), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        _friends
          ..clear()
          ..addAll(
            (data['friends'] as List? ?? [])
                .whereType<Map<String, dynamic>>()
                .map(FriendUser.fromJson),
          );
        _incomingRequests
          ..clear()
          ..addAll(
            (data['incomingRequests'] as List? ?? [])
                .whereType<Map<String, dynamic>>()
                .map(FriendRequestItem.fromJson),
          );
        _outgoingRequests
          ..clear()
          ..addAll(
            (data['outgoingRequests'] as List? ?? [])
                .whereType<Map<String, dynamic>>()
                .map(FriendRequestItem.fromJson),
          );
      }
    } catch (_) {
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<List<FriendUser>> searchUsers(String query) async {
    final headers = _authHeaders;
    final q = query.trim();
    if (headers == null || q.isEmpty) return const [];
    final uri = Uri.parse('$_baseUrl/friends/search')
        .replace(queryParameters: {'q': q});
    final response = await http
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: 10));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception((data['error'] as String?) ?? 'Search failed.');
    }
    return (data['users'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(FriendUser.fromJson)
        .toList();
  }

  Future<String> sendRequest(String userId) async {
    final headers = _authHeaders;
    if (headers == null) throw Exception('Please log in first.');
    final response = await http
        .post(
          Uri.parse('$_baseUrl/friends/request'),
          headers: headers,
          body: jsonEncode({'userId': userId}),
        )
        .timeout(const Duration(seconds: 10));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not send friend request.',
      );
    }
    await load();
    return (data['status'] as String?) ?? 'pending';
  }

  Future<void> acceptRequest(String requestId) async {
    final headers = _authHeaders;
    if (headers == null) return;
    final response = await http
        .post(
          Uri.parse('$_baseUrl/friends/requests/$requestId/accept'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(
        (data['error'] as String?) ?? 'Could not accept request.',
      );
    }
    await load();
  }

  Future<void> removeOrDecline(String id) async {
    final headers = _authHeaders;
    if (headers == null) return;
    final response = await http
        .delete(Uri.parse('$_baseUrl/friends/$id'), headers: headers)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(
        (data['error'] as String?) ?? 'Could not update friendship.',
      );
    }
    await load();
  }
}
