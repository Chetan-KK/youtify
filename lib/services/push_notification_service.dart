import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_service.dart';

class RoomInvitePayload {
  const RoomInvitePayload({
    required this.roomCode,
    required this.senderName,
    required this.roomTitle,
  });

  final String roomCode;
  final String senderName;
  final String roomTitle;
}

class PushNotificationService {
  PushNotificationService._();
  static final instance = PushNotificationService._();

  bool _initialized = false;
  bool _firebaseReady = false;
  String? _currentFcmToken;
  String? _lastSyncedUserId;
  void Function(RoomInvitePayload invite, {required bool openedFromTap})?
  _onRoomInvite;

  Future<void> init({
    required void Function(
      RoomInvitePayload invite, {
      required bool openedFromTap,
    })
    onRoomInvite,
  }) async {
    _onRoomInvite = onRoomInvite;
    if (_initialized) return;
    _initialized = true;

    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS &&
            defaultTargetPlatform != TargetPlatform.macOS)) {
      return;
    }
    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (e) {
      debugPrint('PushNotificationService init skipped: $e');
      return;
    }

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      AuthService.instance.addListener(_onAuthChanged);
      // ignore: deprecated_member_use
      messaging.onTokenRefresh.listen((token) {
        _currentFcmToken = token;
        _uploadToken(token);
      });
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      debugPrint('PushNotificationService: got token=${token != null && token.isNotEmpty}');
      if (token != null && token.isNotEmpty) {
        _currentFcmToken = token;
      }
      _syncTokenIfNeeded();
      if (_currentFcmToken != null && AuthService.instance.token != null) {
        unawaited(_uploadToken(_currentFcmToken!));
      }

      FirebaseMessaging.onMessage.listen((message) {
        final invite = _parseRoomInvite(message.data);
        if (invite != null) {
          _onRoomInvite?.call(invite, openedFromTap: false);
        }
      });

      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final invite = _parseRoomInvite(message.data);
        if (invite != null) {
          _onRoomInvite?.call(invite, openedFromTap: true);
        }
      });

      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        final invite = _parseRoomInvite(initial.data);
        if (invite != null) {
          _onRoomInvite?.call(invite, openedFromTap: true);
        }
      }
    } catch (e) {
      debugPrint('PushNotificationService setup error: $e');
    }
  }

  RoomInvitePayload? _parseRoomInvite(Map<String, dynamic> data) {
    if (AuthService.instance.currentUser == null) return null;
    if (data['type'] != 'room_invite') return null;
    final code = (data['roomCode'] as String?)?.trim().toUpperCase() ?? '';
    if (code.isEmpty) return null;
    return RoomInvitePayload(
      roomCode: code,
      senderName: (data['senderName'] as String?)?.trim() ?? 'A friend',
      roomTitle: (data['roomTitle'] as String?)?.trim() ?? 'Listening Room',
    );
  }

  void _onAuthChanged() {
    if (!_firebaseReady) return;
    _syncTokenIfNeeded();
  }

  void _syncTokenIfNeeded() {
    final userId = AuthService.instance.currentUser?.id;
    if (userId == null) {
      _lastSyncedUserId = null;
      return;
    }
    if (_currentFcmToken == null || userId == _lastSyncedUserId) return;
    _lastSyncedUserId = userId;
    unawaited(_uploadToken(_currentFcmToken!));
  }

  Future<void> _uploadToken(String token) async {
    final authToken = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (authToken == null || base.isEmpty) {
      debugPrint(
        'PushNotificationService: skip upload auth=${authToken != null} base=$base',
      );
      return;
    }
    try {
      final res = await http
          .post(
            Uri.parse('$base/auth/fcm-token'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $authToken',
            },
            body: jsonEncode({'token': token}),
          )
          .timeout(const Duration(seconds: 8));
      debugPrint('PushNotificationService: upload status=${res.statusCode}');
    } catch (e) {
      debugPrint('PushNotificationService: upload error: $e');
    }
  }
}
