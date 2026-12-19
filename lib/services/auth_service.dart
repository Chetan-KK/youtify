import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_user.dart';
import 'room_service.dart';

class AuthException implements Exception {
  const AuthException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AuthService extends ChangeNotifier {
  AuthService._();
  static final instance = AuthService._();

  static const _tokenKey = 'youtify_auth_token';

  AuthUser? _currentUser;
  String? _token;
  bool _loadingProfile = false;

  AuthUser? get currentUser => _currentUser;
  String? get token => _token;
  bool get isAuthenticated =>
      (_currentUser != null || _loadingProfile) &&
      _token != null &&
      _token!.isNotEmpty;
  bool get isLoadingProfile => _loadingProfile;

  String get apiBaseUrl => _baseUrl;

  String get _baseUrl {
    final mode = dotenv.env['APP_MODE']?.trim().toLowerCase();
    if (!kReleaseMode && mode == 'dev') {
      final devUrl = dotenv.env['DEV_API_URL']?.trim();
      if (devUrl != null && devUrl.isNotEmpty) {
        return devUrl.replaceAll(RegExp(r'/$'), '');
      }
      return 'http://127.0.0.1:4000';
    }
    final configured = dotenv.env['AUTH_API_URL']?.trim();
    if (configured != null && configured.isNotEmpty) {
      return configured.replaceAll(RegExp(r'/$'), '');
    }
    return kReleaseMode ? '' : 'http://127.0.0.1:4000';
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_tokenKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        _token = savedToken;
        // Refresh profile in the background so unreachable/slow servers don't
        // block runApp() and trigger an Android startup ANR.
        unawaited(refreshProfile());
      }
    } catch (_) {
      // Ignore storage initialization failures in restricted environments.
    }
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = false,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (auth && _token != null) 'Authorization': 'Bearer $_token',
    };

    late http.Response response;
    try {
      switch (method) {
        case 'GET':
          response = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 12));
        case 'PATCH':
          response = await http
              .patch(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(const Duration(seconds: 12));
        default:
          response = await http
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(const Duration(seconds: 12));
      }
    } catch (_) {
      throw const AuthException(
        'Cannot reach auth server. Make sure the server is running and AUTH_API_URL is set.',
      );
    }

    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException(
        data['error'] as String? ?? 'Authentication request failed.',
        statusCode: response.statusCode,
      );
    }
    return data;
  }

  Future<void> _saveSession(String token, AuthUser user) async {
    _token = token;
    _currentUser = user;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    } catch (_) {}
  }

  Future<({String message, String? devOtp})> requestOtp(
    String email, {
    String purpose = 'signup',
  }) async {
    final data = await _request(
      'POST',
      '/auth/request-otp',
      body: {'email': email.trim(), 'purpose': purpose},
    );
    return (
      message: data['message'] as String? ?? 'Verification code sent.',
      devOtp: data['devOtp'] as String?,
    );
  }

  Future<String> verifySignupOtp(String email, String code) =>
      _verifyPurposeOtp(email, code, purpose: 'signup');

  Future<String> verifyResetOtp(String email, String code) =>
      _verifyPurposeOtp(email, code, purpose: 'reset');

  Future<String> _verifyPurposeOtp(
    String email,
    String code, {
    required String purpose,
  }) async {
    final data = await _request(
      'POST',
      '/auth/verify-otp',
      body: {'email': email.trim(), 'code': code.trim(), 'purpose': purpose},
    );
    final token = data['verificationToken'] as String?;
    if (token == null || token.isEmpty) {
      throw const AuthException('Verification token missing.');
    }
    return token;
  }

  Future<AuthUser> resetPassword({
    required String verificationToken,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/auth/reset-password',
      body: {
        'verificationToken': verificationToken,
        'password': password,
      },
    );
    final token = data['token'] as String;
    final user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession(token, user);
    return user;
  }

  Future<AuthUser> verifyLoginOtp(String email, String code) async {
    final data = await _request(
      'POST',
      '/auth/verify-otp',
      body: {'email': email.trim(), 'code': code.trim(), 'purpose': 'login'},
    );
    final token = data['token'] as String;
    final user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession(token, user);
    return user;
  }

  Future<AuthUser> register({
    required String verificationToken,
    required String name,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/auth/register',
      body: {
        'verificationToken': verificationToken,
        'name': name.trim(),
        'password': password,
      },
    );
    final token = data['token'] as String;
    final user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession(token, user);
    return user;
  }

  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
    );
    final token = data['token'] as String;
    final user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession(token, user);
    return user;
  }

  Future<void> refreshProfile() async {
    if (_token == null) return;
    _loadingProfile = true;
    notifyListeners();
    try {
      final data = await _request('GET', '/auth/me', auth: true);
      _currentUser = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    } on AuthException catch (e) {
      if (e.statusCode == 401) {
        await logout();
      }
    } finally {
      _loadingProfile = false;
      notifyListeners();
    }
  }

  Future<AuthUser> updateName(String name) async {
    final data = await _request(
      'PATCH',
      '/auth/me',
      body: {'name': name.trim()},
      auth: true,
    );
    final user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    _currentUser = user;
    notifyListeners();
    return user;
  }

  Future<AuthUser> updateAvatarUrl(String? avatarUrl) async {
    final data = await _request(
      'PATCH',
      '/auth/me',
      body: {'avatarUrl': avatarUrl?.trim() ?? ''},
      auth: true,
    );
    final user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    _currentUser = user;
    notifyListeners();
    return user;
  }

  Future<String> sendFeedback({
    required String email,
    required String message,
  }) async {
    final data = await _request(
      'POST',
      '/feedback',
      body: {'email': email.trim(), 'message': message.trim()},
    );
    return (data['message'] as String?) ??
        'Thank you! Your feedback has been sent.';
  }

  Future<void> incrementPlayedCount() async {
    final user = _currentUser;
    if (user == null || _token == null) return;
    _currentUser = user.copyWith(playedCount: user.playedCount + 1);
    notifyListeners();
    try {
      final data = await _request('POST', '/auth/played', auth: true);
      final serverCount = (data['playedCount'] as num?)?.toInt();
      if (serverCount != null && _currentUser != null) {
        _currentUser = _currentUser!.copyWith(playedCount: serverCount);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> logout() async {
    if (RoomService.instance.inRoom) {
      await RoomService.instance.leaveRoom();
    }
    final activeToken = _token;
    if (activeToken != null && _baseUrl.isNotEmpty) {
      try {
        await http
            .post(
              Uri.parse('$_baseUrl/auth/fcm-token'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $activeToken',
              },
              body: jsonEncode({'token': null}),
            )
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    _token = null;
    _currentUser = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (_) {}
  }
}
