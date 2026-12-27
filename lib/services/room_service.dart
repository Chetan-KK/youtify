import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/media_models.dart';
import 'auth_service.dart';
import 'player_service.dart';

class RoomException implements Exception {
  const RoomException(this.message);
  final String message;

  @override
  String toString() => message;
}

class RoomMember {
  const RoomMember({
    required this.id,
    required this.name,
    required this.isOwner,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final bool isOwner;
  final String? avatarUrl;

  factory RoomMember.fromJson(Map<String, dynamic> json) => RoomMember(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'Listener',
    isOwner: json['isOwner'] == true,
    avatarUrl: json['avatarUrl'] as String?,
  );
}

class RoomState {
  const RoomState({
    required this.code,
    required this.title,
    required this.ownerId,
    required this.ownerName,
    required this.queue,
    required this.currentIndex,
    required this.isPlaying,
    required this.positionMs,
    required this.updatedAt,
    required this.maxMembers,
    required this.members,
    this.isShared = false,
  });

  final String code;
  final String title;
  final String ownerId;
  final String ownerName;
  final List<Video> queue;
  final int currentIndex;
  final bool isPlaying;
  final int positionMs;
  final int updatedAt;
  final int maxMembers;
  final List<RoomMember> members;
  final bool isShared;

  Video? get currentTrack => (currentIndex >= 0 && currentIndex < queue.length)
      ? queue[currentIndex]
      : null;

  factory RoomState.fromJson(Map<String, dynamic> json) => RoomState(
    code: json['code'] as String? ?? '',
    title: json['title'] as String? ?? 'Listening Room',
    ownerId: json['ownerId'] as String? ?? '',
    ownerName: json['ownerName'] as String? ?? 'Host',
    queue: (json['queue'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Video.fromJson)
        .toList(),
    currentIndex: (json['currentIndex'] as num?)?.toInt() ?? 0,
    isPlaying: json['isPlaying'] == true,
    positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
    updatedAt:
        (json['updatedAt'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch,
    maxMembers: (json['maxMembers'] as num?)?.toInt() ?? 4,
    members: (json['members'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(RoomMember.fromJson)
        .toList(),
    isShared: json['isShared'] == true,
  );
}

class RoomService extends ChangeNotifier {
  RoomService._();
  static final instance = RoomService._();

  RoomState? _room;
  String? _memberId;
  String? _endedMessage;
  final Set<String> _queuedTrackIds = {};
  http.Client? _sseClient;
  StreamSubscription<String>? _sseSub;
  Timer? _seekDebounce;
  Timer? _ownerHeartbeat;
  Timer? _listenerSyncTimer;
  Timer? _sseReconnectTimer;
  bool _applyingRemote = false;
  bool _listenerPaused = false;
  bool _suppressOwnerListener = false;
  bool? _lastOwnerPlaying;
  String? _lastOwnerVideoId;
  int _lastOwnerPosMs = 0;
  DateTime _lastOwnerPosAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastRemoteSeekAt = DateTime.fromMillisecondsSinceEpoch(0);

  RoomState? get room => _room;
  bool get inRoom => _room != null;
  bool get isOwner =>
      _room != null && AuthService.instance.currentUser?.id == _room!.ownerId;
  String? get currentMemberId =>
      AuthService.instance.currentUser?.id ?? _memberId;
  bool get canAddToQueue =>
      _room != null && (isOwner || _room!.isShared);
  bool canModifyTrack(Video track, int index) {
    final active = _room;
    if (active == null) return false;
    if (index == active.currentIndex) return false;
    if (isOwner) return true;
    if (!active.isShared) return false;
    final me = currentMemberId;
    return me != null && track.addedById == me;
  }
  bool get isListenerPaused => _listenerPaused;
  bool get isApplyingRemote => _applyingRemote;
  String? get endedMessage => _endedMessage;

  bool get hasQueuedTracks {
    final active = _room;
    if (active == null) return false;
    if (PlayerService.instance.manualQueueCount > 0) return true;
    if (active.currentIndex < 0 ||
        active.currentIndex + 1 >= active.queue.length) {
      return false;
    }
    return active.queue
        .sublist(active.currentIndex + 1)
        .any(
          (t) =>
              _queuedTrackIds.contains(t.id) ||
              (active.isShared &&
                  t.addedById != null &&
                  t.addedById != active.ownerId),
        );
  }

  String? consumeEndedMessage() {
    final msg = _endedMessage;
    _endedMessage = null;
    return msg;
  }

  Future<RoomState> createRoom({
    required String title,
    List<Video> tracks = const [],
    int initialIndex = 0,
    bool isShared = false,
  }) async {
    if (!AuthService.instance.isAuthenticated ||
        AuthService.instance.token == null) {
      throw const RoomException('Log in to start a room.');
    }
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) {
      throw const RoomException('Server URL is not configured.');
    }
    if (tracks.isEmpty && !isShared) {
      throw const RoomException('At least one song is required.');
    }

    await leaveRoom();

    final response = await http
        .post(
          Uri.parse('$base/rooms'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${AuthService.instance.token}',
          },
          body: jsonEncode({
            'title': title,
            'tracks': tracks.take(100).map((t) => t.toJson()).toList(),
            'initialIndex': initialIndex,
            'isShared': isShared,
            'ownerName': AuthService.instance.currentUser?.name ?? 'Host',
            'ownerAvatarUrl': AuthService.instance.currentUser?.avatarUrl,
          }),
        )
        .timeout(const Duration(seconds: 12));

    final data = _decodeJson(response.body);
    if (response.statusCode != 201) {
      throw RoomException(data['error'] as String? ?? 'Could not create room.');
    }

    final created = RoomState.fromJson(data['room'] as Map<String, dynamic>);
    _room = created;
    _memberId = created.ownerId;
    _endedMessage = null;
    notifyListeners();

    final track = created.currentTrack;
    if (PlayerService.instance.isSmartShuffle) {
      PlayerService.instance.resetSmartShuffleToOff();
    }
    if (track != null) {
      PlayerService.instance.playTrack(
        track,
        queue: created.queue,
        queueTitle: 'Room ${created.code}',
        preserveManualQueue: false,
      );
    }

    _connectEvents(created.code, _memberId!);
    _attachOwnerListener();
    _startOwnerHeartbeat();
    return created;
  }

  Future<RoomState> joinRoom(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.length != 7) {
      throw const RoomException('Enter a valid 7-character room ID.');
    }
    if (_room?.code == code) {
      throw const RoomException('You are already in this room.');
    }
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) {
      throw const RoomException('Server URL is not configured.');
    }

    await leaveRoom();

    final token = AuthService.instance.token;
    final user = AuthService.instance.currentUser;
    final clientId =
        user?.id ?? 'guest_${DateTime.now().millisecondsSinceEpoch}';
    final response = await http
        .post(
          Uri.parse('$base/rooms/$code/join'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'clientId': clientId,
            'name': user?.name ?? 'Listener',
            'avatarUrl': user?.avatarUrl,
          }),
        )
        .timeout(const Duration(seconds: 12));

    final data = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw RoomException(data['error'] as String? ?? 'Could not join room.');
    }

    final joined = RoomState.fromJson(data['room'] as Map<String, dynamic>);
    _room = joined;
    _memberId = (data['memberId'] as String?) ?? clientId;
    _endedMessage = null;
    _listenerPaused = false;
    notifyListeners();

    _applyRemoteState(joined, forceSeek: true);
    _connectEvents(joined.code, _memberId!);
    _startListenerSync(joined.code);
    return joined;
  }

  Future<void> inviteFriend(String friendId) async {
    final active = _room;
    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (active == null || token == null || base.isEmpty) {
      throw const RoomException('You must be logged in and in a room.');
    }
    final response = await http
        .post(
          Uri.parse('$base/rooms/${active.code}/invite'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'friendId': friendId}),
        )
        .timeout(const Duration(seconds: 10));
    final data = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw RoomException(data['error'] as String? ?? 'Could not send invite.');
    }
  }

  Future<void> leaveRoom() async {
    _detachOwnerListener();
    _seekDebounce?.cancel();
    _seekDebounce = null;
    _ownerHeartbeat?.cancel();
    _ownerHeartbeat = null;
    _listenerSyncTimer?.cancel();
    _listenerSyncTimer = null;
    _sseReconnectTimer?.cancel();
    _sseReconnectTimer = null;
    await _sseSub?.cancel();
    _sseSub = null;
    _sseClient?.close();
    _sseClient = null;

    final active = _room;
    final memberId = _memberId;
    final wasOwner = isOwner;
    _room = null;
    _memberId = null;
    _listenerPaused = false;
    _queuedTrackIds.clear();
    notifyListeners();

    if (active == null) return;
    if (!wasOwner) {
      await PlayerService.instance.stop();
    }
    final base = AuthService.instance.apiBaseUrl;
    final token = AuthService.instance.token;
    if (base.isEmpty) return;

    try {
      if (wasOwner && token != null) {
        await http
            .delete(
              Uri.parse('$base/rooms/${active.code}'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 6));
      } else {
        await http
            .post(
              Uri.parse('$base/rooms/${active.code}/leave'),
              headers: {
                'Content-Type': 'application/json',
                if (token != null) 'Authorization': 'Bearer $token',
              },
              body: jsonEncode({'memberId': memberId}),
            )
            .timeout(const Duration(seconds: 6));
      }
    } catch (_) {}
  }

  void _attachOwnerListener() {
    _detachOwnerListener();
    final player = PlayerService.instance;
    _lastOwnerPlaying = player.isPlaying;
    _lastOwnerVideoId = player.currentVideo?.id;
    _lastOwnerPosMs = player.position.inMilliseconds;
    _lastOwnerPosAt = DateTime.now();
    player.addListener(_onOwnerPlayerChanged);
  }

  void _detachOwnerListener() {
    PlayerService.instance.removeListener(_onOwnerPlayerChanged);
  }

  void _onOwnerPlayerChanged() {
    final active = _room;
    if (active == null || !isOwner || _suppressOwnerListener) return;
    final player = PlayerService.instance;
    final currentId = player.currentVideo?.id;
    final now = DateTime.now();
    final posMs = player.position.inMilliseconds;

    if (currentId != null && currentId != _lastOwnerVideoId) {
      _lastOwnerVideoId = currentId;
      _lastOwnerPlaying = player.isPlaying;
      _lastOwnerPosMs = posMs;
      _lastOwnerPosAt = now;
      final idx = active.queue.indexWhere((t) => t.id == currentId);
      if (idx >= 0) {
        _pushOwnerState(
          currentIndex: idx,
          isPlaying: player.isPlaying,
          positionMs: posMs,
          forceSeek: true,
        );
      }
      return;
    }

    if (_lastOwnerPlaying != player.isPlaying) {
      _lastOwnerPlaying = player.isPlaying;
      _lastOwnerPosMs = posMs;
      _lastOwnerPosAt = now;
      _pushOwnerState(isPlaying: player.isPlaying, positionMs: posMs);
      return;
    }

    final elapsedMs = player.isPlaying
        ? now.difference(_lastOwnerPosAt).inMilliseconds
        : 0;
    final expectedMs = _lastOwnerPosMs + elapsedMs;
    if ((posMs - expectedMs).abs() > 2500) {
      _lastOwnerPosMs = posMs;
      _lastOwnerPosAt = now;
      _seekDebounce?.cancel();
      _seekDebounce = Timer(const Duration(milliseconds: 250), () {
        _pushOwnerState(
          positionMs: PlayerService.instance.position.inMilliseconds,
          isPlaying: PlayerService.instance.isPlaying,
          forceSeek: true,
        );
      });
    } else {
      _lastOwnerPosMs = posMs;
      _lastOwnerPosAt = now;
    }
  }

  void _startListenerSync(String code) {
    _listenerSyncTimer?.cancel();
    _listenerSyncTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_room?.code != code || isOwner) return;
      final base = AuthService.instance.apiBaseUrl;
      if (base.isEmpty) return;
      try {
        final uri = Uri.parse('$base/rooms/$code').replace(
          queryParameters: _memberId != null ? {'memberId': _memberId} : null,
        );
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 404) {
          _handleRoomEnded('The host ended the room.');
          return;
        }
        if (response.statusCode == 200) {
          final data = _decodeJson(response.body);
          if (data['room'] is Map<String, dynamic>) {
            final next = RoomState.fromJson(
              data['room'] as Map<String, dynamic>,
            );
            _room = next;
            notifyListeners();
            _applyRemoteState(next);
          }
        }
      } catch (_) {}
    });
  }

  void _handleRoomEnded(String reason, {bool stopPlayback = true}) {
    if (_room == null && _endedMessage != null) return;
    _detachOwnerListener();
    _endedMessage = reason;
    _room = null;
    _memberId = null;
    _listenerPaused = false;
    _queuedTrackIds.clear();
    _ownerHeartbeat?.cancel();
    _listenerSyncTimer?.cancel();
    _sseReconnectTimer?.cancel();
    _seekDebounce?.cancel();
    _sseSub?.cancel();
    _sseClient?.close();
    if (stopPlayback) {
      PlayerService.instance.stop();
    }
    notifyListeners();
  }

  int _ownerPollTick = 0;

  void _startOwnerHeartbeat() {
    _ownerHeartbeat?.cancel();
    _ownerPollTick = 0;
    _ownerHeartbeat = Timer.periodic(const Duration(seconds: 4), (_) async {
      final active = _room;
      if (active == null || !isOwner) return;
      _ownerPollTick += 1;
      final player = PlayerService.instance;
      final currentId = player.currentVideo?.id;
      final idx = currentId != null
          ? active.queue.indexWhere((t) => t.id == currentId)
          : active.currentIndex;
      if (idx >= 0 &&
          (idx != active.currentIndex ||
              player.isPlaying != active.isPlaying ||
              (player.position.inMilliseconds - active.positionMs).abs() >
                  3500)) {
        await _pushOwnerState(
          currentIndex: idx,
          isPlaying: player.isPlaying,
          positionMs: player.position.inMilliseconds,
        );
      } else if (_ownerPollTick % 5 == 0) {
        final base = AuthService.instance.apiBaseUrl;
        if (base.isEmpty) return;
        try {
          final res = await http
              .get(Uri.parse('$base/rooms/${active.code}'))
              .timeout(const Duration(seconds: 6));
          if (res.statusCode == 404 && _room?.code == active.code) {
            _handleRoomEnded(
              'Something went wrong. The room has ended.',
              stopPlayback: false,
            );
          } else if (res.statusCode == 200 && _room?.code == active.code) {
            final data = _decodeJson(res.body);
            if (data['room'] is Map<String, dynamic>) {
              _room = RoomState.fromJson(data['room'] as Map<String, dynamic>);
              notifyListeners();
            }
          }
        } catch (_) {}
      }
    });
  }

  Future<void> ownerPlayAt(int index) async {
    final active = _room;
    if (active == null || !isOwner) return;
    if (index < 0 || index >= active.queue.length) return;
    final track = active.queue[index];
    _suppressOwnerListener = true;
    try {
      PlayerService.instance.playTrack(
        track,
        queue: active.queue,
        queueTitle: 'Room ${active.code}',
      );
      _lastOwnerVideoId = track.id;
      _lastOwnerPlaying = true;
      _lastOwnerPosMs = 0;
      _lastOwnerPosAt = DateTime.now();
    } finally {
      _suppressOwnerListener = false;
    }
    await _pushOwnerState(
      currentIndex: index,
      isPlaying: true,
      positionMs: 0,
      forceSeek: true,
    );
  }

  Future<void> ownerTogglePlayPause() async {
    final active = _room;
    if (active == null || !isOwner) return;
    final nextPlaying = !PlayerService.instance.isPlaying;
    _suppressOwnerListener = true;
    try {
      await PlayerService.instance.setPlaying(nextPlaying);
      _lastOwnerPlaying = nextPlaying;
      _lastOwnerPosMs = PlayerService.instance.position.inMilliseconds;
      _lastOwnerPosAt = DateTime.now();
    } finally {
      _suppressOwnerListener = false;
    }
    await _pushOwnerState(
      isPlaying: nextPlaying,
      positionMs: PlayerService.instance.position.inMilliseconds,
    );
  }

  void ownerSeekTo(Duration target) {
    final active = _room;
    if (active == null || !isOwner) return;
    _suppressOwnerListener = true;
    try {
      PlayerService.instance.seekTo(target);
      _lastOwnerPosMs = target.inMilliseconds;
      _lastOwnerPosAt = DateTime.now();
    } finally {
      _suppressOwnerListener = false;
    }
    _seekDebounce?.cancel();
    _seekDebounce = Timer(const Duration(milliseconds: 250), () {
      _pushOwnerState(
        positionMs: target.inMilliseconds,
        isPlaying: PlayerService.instance.isPlaying,
        forceSeek: true,
      );
    });
  }

  Future<void> toggleSharedMode(bool isShared) async {
    final active = _room;
    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (active == null || !isOwner || token == null || base.isEmpty) return;

    final response = await http
        .post(
          Uri.parse('$base/rooms/${active.code}/settings'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'isShared': isShared}),
        )
        .timeout(const Duration(seconds: 10));
    final data = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw RoomException(
        data['error'] as String? ?? 'Could not update room settings.',
      );
    }
    _room = RoomState.fromJson(data['room'] as Map<String, dynamic>);
    notifyListeners();
  }

  Future<void> ownerAddTrack(Video track) => addTrack(track);

  Future<void> addTrack(Video track) async {
    final active = _room;
    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (active == null || !canAddToQueue || base.isEmpty) return;
    if (active.queue.isNotEmpty && active.queue.last.id == track.id) return;
    final hadEmptyQueue = active.queue.isEmpty;

    final response = await http
        .post(
          Uri.parse('$base/rooms/${active.code}/queue/add'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'track': track.toJson(),
            if (_memberId != null) 'memberId': _memberId,
          }),
        )
        .timeout(const Duration(seconds: 10));
    final data = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw RoomException(data['error'] as String? ?? 'Could not add song.');
    }
    _room = RoomState.fromJson(data['room'] as Map<String, dynamic>);
    _queuedTrackIds.add(track.id);
    final current = _room!.currentTrack;
    if (isOwner && hadEmptyQueue && current != null) {
      _suppressOwnerListener = true;
      try {
        PlayerService.instance.playTrack(
          current,
          queue: _room!.queue,
          queueTitle: 'Room ${_room!.code}',
          preserveManualQueue: false,
        );
        _lastOwnerVideoId = current.id;
        _lastOwnerPlaying = true;
        _lastOwnerPosMs = 0;
        _lastOwnerPosAt = DateTime.now();
      } finally {
        _suppressOwnerListener = false;
      }
    } else if (PlayerService.instance.currentVideo?.id == current?.id) {
      PlayerService.instance.updateQueueOrder(
        _room!.queue,
        currentIndex: _room!.currentIndex,
      );
    }
    notifyListeners();
  }

  Future<void> ownerRemoveTrack(int index) => removeTrack(index);

  Future<void> removeTrack(int index) async {
    final active = _room;
    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (active == null || base.isEmpty) return;
    if (index < 0 || index >= active.queue.length) return;
    if (!canModifyTrack(active.queue[index], index)) return;

    final response = await http
        .post(
          Uri.parse('$base/rooms/${active.code}/queue/remove'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'index': index,
            if (_memberId != null) 'memberId': _memberId,
          }),
        )
        .timeout(const Duration(seconds: 10));
    final data = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw RoomException(data['error'] as String? ?? 'Could not remove song.');
    }
    _room = RoomState.fromJson(data['room'] as Map<String, dynamic>);
    if (PlayerService.instance.currentVideo?.id == _room!.currentTrack?.id) {
      PlayerService.instance.updateQueueOrder(
        _room!.queue,
        currentIndex: _room!.currentIndex,
      );
    }
    notifyListeners();
  }

  Future<void> ownerReorderTrack(int oldIndex, int newIndex) =>
      reorderTrack(oldIndex, newIndex);

  Future<void> reorderTrack(int oldIndex, int newIndex) async {
    final active = _room;
    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (active == null || !isOwner || token == null || base.isEmpty) return;
    if (oldIndex < 0 ||
        oldIndex >= active.queue.length ||
        newIndex < 0 ||
        newIndex >= active.queue.length) {
      return;
    }
    if (oldIndex == newIndex) return;

    final updatedQueue = List<Video>.from(active.queue);
    final moved = updatedQueue.removeAt(oldIndex);
    updatedQueue.insert(newIndex, moved);
    var nextCurrent = active.currentIndex;
    if (oldIndex == nextCurrent) {
      nextCurrent = newIndex;
    } else if (oldIndex < nextCurrent && newIndex >= nextCurrent) {
      nextCurrent -= 1;
    } else if (oldIndex > nextCurrent && newIndex <= nextCurrent) {
      nextCurrent += 1;
    }

    _room = RoomState(
      code: active.code,
      title: active.title,
      ownerId: active.ownerId,
      ownerName: active.ownerName,
      queue: updatedQueue,
      currentIndex: nextCurrent,
      isPlaying: active.isPlaying,
      positionMs: active.positionMs,
      updatedAt: active.updatedAt,
      maxMembers: active.maxMembers,
      members: active.members,
      isShared: active.isShared,
    );
    if (PlayerService.instance.currentVideo?.id == _room!.currentTrack?.id) {
      PlayerService.instance.updateQueueOrder(
        updatedQueue,
        currentIndex: _room!.currentIndex,
      );
    }
    notifyListeners();

    final response = await http
        .post(
          Uri.parse('$base/rooms/${active.code}/queue/reorder'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'oldIndex': oldIndex,
            'newIndex': newIndex,
            if (_memberId != null) 'memberId': _memberId,
          }),
        )
        .timeout(const Duration(seconds: 10));
    final data = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw RoomException(
        data['error'] as String? ?? 'Could not reorder songs.',
      );
    }
    _room = RoomState.fromJson(data['room'] as Map<String, dynamic>);
    PlayerService.instance.updateQueueOrder(
      _room!.queue,
      currentIndex: _room!.currentIndex,
    );
    notifyListeners();
  }

  Future<void> clearQueuedTracks() async {
    final active = _room;
    if (active == null || !isOwner) return;
    final nextQueue = <Video>[];
    for (var i = 0; i < active.queue.length; i++) {
      final t = active.queue[i];
      final isUserQueued =
          i > active.currentIndex &&
          (_queuedTrackIds.contains(t.id) ||
              (active.isShared &&
                  t.addedById != null &&
                  t.addedById != active.ownerId) ||
              i <=
                  active.currentIndex +
                      PlayerService.instance.manualQueueCount);
      if (!isUserQueued) {
        nextQueue.add(t);
      }
    }
    _queuedTrackIds.clear();
    _suppressOwnerListener = true;
    try {
      _room = RoomState(
        code: active.code,
        title: active.title,
        ownerId: active.ownerId,
        ownerName: active.ownerName,
        queue: nextQueue,
        currentIndex: active.currentIndex,
        isPlaying: active.isPlaying,
        positionMs: active.positionMs,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
        maxMembers: active.maxMembers,
        members: active.members,
        isShared: active.isShared,
      );
      PlayerService.instance.clearManualQueue();
      if (PlayerService.instance.currentVideo?.id ==
          _room!.currentTrack?.id) {
        PlayerService.instance.updateQueueOrder(
          nextQueue,
          currentIndex: _room!.currentIndex,
        );
      }
      notifyListeners();
    } finally {
      _suppressOwnerListener = false;
    }
    await _pushOwnerState(
      queue: nextQueue,
      currentIndex: active.currentIndex,
    );
  }

  Future<void> ownerPlayExternal(
    Video video, {
    List<Video>? queue,
    String? title,
  }) async {
    final active = _room;
    if (active == null || !isOwner) return;

    final preservedQueued = <Video>[];
    final preservedIds = <String>{};
    if (active.currentIndex >= 0 &&
        active.currentIndex + 1 < active.queue.length) {
      for (var i = active.currentIndex + 1; i < active.queue.length; i++) {
        final t = active.queue[i];
        final isQueued =
            _queuedTrackIds.contains(t.id) ||
            (active.isShared &&
                t.addedById != null &&
                t.addedById != active.ownerId) ||
            i <=
                active.currentIndex + PlayerService.instance.manualQueueCount;
        if (isQueued && t.id != video.id) {
          preservedIds.add(t.id);
          preservedQueued.add(t);
        }
      }
    }

    final nextQueue = <Video>[];
    final seen = <String>{};
    for (final item in (queue != null && queue.isNotEmpty ? queue : [video])) {
      if (item.id.isNotEmpty &&
          !preservedIds.contains(item.id) &&
          seen.add(item.id)) {
        nextQueue.add(item);
        if (nextQueue.length >= 100) break;
      }
    }
    var idx = nextQueue.indexWhere((t) => t.id == video.id);
    if (idx < 0) {
      nextQueue.insert(0, video);
      idx = 0;
    }
    if (preservedQueued.isNotEmpty) {
      nextQueue.insertAll(idx + 1, preservedQueued);
    }
    final nextTitle = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : video.title;

    _suppressOwnerListener = true;
    try {
      _room = RoomState(
        code: active.code,
        title: nextTitle,
        ownerId: active.ownerId,
        ownerName: active.ownerName,
        queue: nextQueue,
        currentIndex: idx,
        isPlaying: true,
        positionMs: 0,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
        maxMembers: active.maxMembers,
        members: active.members,
        isShared: active.isShared,
      );
      notifyListeners();
      PlayerService.instance.playTrack(
        video,
        queue: nextQueue,
        queueTitle: 'Room ${active.code}',
        preserveManualQueue: false,
        manualQueueCountOverride: preservedQueued.length,
      );
      _lastOwnerVideoId = video.id;
      _lastOwnerPlaying = true;
      _lastOwnerPosMs = 0;
      _lastOwnerPosAt = DateTime.now();
    } finally {
      _suppressOwnerListener = false;
    }

    await _pushOwnerState(
      title: nextTitle,
      queue: nextQueue,
      currentIndex: idx,
      isPlaying: true,
      positionMs: 0,
      forceSeek: true,
    );
  }

  Future<void> ownerAppendRecommendations(
    String seedVideoId,
    List<Video> recommended,
  ) async {
    final active = _room;
    if (active == null || !isOwner) return;
    if (active.currentTrack?.id != seedVideoId || active.currentIndex < 0) {
      return;
    }

    final preservedHead = <Video>[];
    final existingIds = <String>{};
    for (var i = 0; i < active.queue.length; i++) {
      final t = active.queue[i];
      final isCurrentOrBefore = i <= active.currentIndex;
      final isQueued =
          _queuedTrackIds.contains(t.id) ||
          (active.isShared &&
              t.addedById != null &&
              t.addedById != active.ownerId) ||
          i <= active.currentIndex + PlayerService.instance.manualQueueCount;
      if ((isCurrentOrBefore || isQueued) && existingIds.add(t.id)) {
        preservedHead.add(t);
      }
    }

    final nextQueue = List<Video>.from(preservedHead);
    for (final t in recommended) {
      if (nextQueue.length >= 100) break;
      if (t.id.isNotEmpty && existingIds.add(t.id)) {
        nextQueue.add(t);
      }
    }
    final unchanged =
        nextQueue.length == active.queue.length &&
        List.generate(
          nextQueue.length,
          (i) => nextQueue[i].id == active.queue[i].id,
        ).every((same) => same);
    if (unchanged) return;

    _suppressOwnerListener = true;
    try {
      _room = RoomState(
        code: active.code,
        title: active.title,
        ownerId: active.ownerId,
        ownerName: active.ownerName,
        queue: nextQueue,
        currentIndex: active.currentIndex,
        isPlaying: active.isPlaying,
        positionMs: active.positionMs,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
        maxMembers: active.maxMembers,
        members: active.members,
        isShared: active.isShared,
      );
      PlayerService.instance.updateQueueOrder(
        nextQueue,
        currentIndex: active.currentIndex,
      );
      notifyListeners();
    } finally {
      _suppressOwnerListener = false;
    }

    await _pushOwnerState(
      queue: nextQueue,
      currentIndex: active.currentIndex,
    );
  }

  Future<void> _pushOwnerState({
    String? title,
    List<Video>? queue,
    int? currentIndex,
    bool? isPlaying,
    int? positionMs,
    bool forceSeek = false,
  }) async {
    final active = _room;
    final token = AuthService.instance.token;
    final base = AuthService.instance.apiBaseUrl;
    if (active == null || !isOwner || token == null || base.isEmpty) return;

    try {
      final response = await http
          .post(
            Uri.parse('$base/rooms/${active.code}/state'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'title': ?title,
              if (queue != null) 'queue': queue.map((t) => t.toJson()).toList(),
              'currentIndex': ?currentIndex,
              'isPlaying': ?isPlaying,
              'positionMs': ?positionMs,
              if (forceSeek) 'forceSeek': true,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 404 && _room?.code == active.code) {
        _handleRoomEnded(
          'Something went wrong. The room has ended.',
          stopPlayback: false,
        );
        return;
      }
      if (response.statusCode == 200) {
        final data = _decodeJson(response.body);
        if (data['room'] is Map<String, dynamic>) {
          _room = RoomState.fromJson(data['room'] as Map<String, dynamic>);
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  void _connectEvents(String code, String memberId) {
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) return;

    final client = http.Client();
    _sseClient = client;
    final uri = Uri.parse('$base/rooms/$code/events')
        .replace(queryParameters: {'memberId': memberId});
    final request = http.Request('GET', uri)
      ..headers['Accept'] = 'text/event-stream';

    client
        .send(request)
        .then((streamed) {
          if (streamed.statusCode != 200) return;
          String currentEvent = 'message';
          final dataLines = <String>[];

          _sseSub = streamed.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .listen(
                (line) {
                  if (line.isEmpty) {
                    if (dataLines.isNotEmpty) {
                      _handleSseEvent(currentEvent, dataLines.join('\n'));
                    }
                    currentEvent = 'message';
                    dataLines.clear();
                    return;
                  }
                  if (line.startsWith(':')) return;
                  if (line.startsWith('event:')) {
                    currentEvent = line.substring(6).trim();
                  } else if (line.startsWith('data:')) {
                    dataLines.add(line.substring(5).trim());
                  }
                },
                onDone: () => _scheduleSseReconnect(code, memberId),
                onError: (_) => _scheduleSseReconnect(code, memberId),
              );
        })
        .catchError((_) => _scheduleSseReconnect(code, memberId));
  }

  void _scheduleSseReconnect(String code, String memberId) {
    if (_room?.code != code) return;
    _sseReconnectTimer?.cancel();
    _sseReconnectTimer = Timer(const Duration(seconds: 2), () {
      if (_room?.code == code) {
        _connectEvents(code, memberId);
      }
    });
  }

  void _handleSseEvent(String eventName, String rawData) {
    final decoded = _decodeJson(rawData);
    if (eventName == 'ended') {
      _handleRoomEnded(
        (decoded['reason'] as String?) ?? 'The host ended the room.',
      );
      return;
    }

    if (eventName == 'state' && decoded.isNotEmpty) {
      final prev = _room;
      final next = RoomState.fromJson(decoded);
      final forceSeek = decoded['forceSeek'] == true;
      _room = next;
      notifyListeners();
      if (!isOwner) {
        _applyRemoteState(next, forceSeek: forceSeek);
      } else {
        final current = next.currentTrack;
        if (prev?.queue.isEmpty == true &&
            current != null &&
            PlayerService.instance.currentVideo?.id != current.id) {
          _suppressOwnerListener = true;
          try {
            PlayerService.instance.playTrack(
              current,
              queue: next.queue,
              queueTitle: 'Room ${next.code}',
            );
            _lastOwnerVideoId = current.id;
            _lastOwnerPlaying = next.isPlaying;
            _lastOwnerPosMs = next.positionMs;
            _lastOwnerPosAt = DateTime.now();
          } finally {
            _suppressOwnerListener = false;
          }
        } else if (next.queue.isNotEmpty &&
            PlayerService.instance.currentVideo?.id == current?.id) {
          PlayerService.instance.updateQueueOrder(
            next.queue,
            currentIndex: next.currentIndex,
          );
        }
      }
    }
  }

  void setListenerPaused(bool paused) {
    if (_listenerPaused == paused) return;
    _listenerPaused = paused;
    notifyListeners();
  }

  Future<void> resumeListenerAtRoomPosition() async {
    final active = _room;
    if (active == null || isOwner) return;
    _listenerPaused = false;
    notifyListeners();
    _applyRemoteState(active, forceSeek: true);
  }

  void _applyRemoteState(RoomState next, {bool forceSeek = false}) {
    if (_applyingRemote) return;
    final target = next.currentTrack;
    if (target == null) return;
    _applyingRemote = true;

    try {
      final player = PlayerService.instance;
      if (_listenerPaused) {
        if (player.currentVideo?.id == target.id) {
          player.updateQueueOrder(next.queue, currentIndex: next.currentIndex);
        }
        if (player.isPlaying) {
          player.setPlaying(false);
        }
        return;
      }

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final elapsedMs = next.isPlaying
          ? (nowMs - next.updatedAt).clamp(0, 120000)
          : 0;
      final expectedPos = Duration(milliseconds: next.positionMs + elapsedMs);

      if (player.currentVideo?.id != target.id) {
        player.playTrack(
          target,
          queue: next.queue,
          queueTitle: 'Room ${next.code}',
        );
        _lastRemoteSeekAt = DateTime.now();
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (_room?.code != next.code || _listenerPaused) return;
          if (player.currentVideo?.id != target.id) return;
          if (expectedPos.inMilliseconds > 2500) {
            _lastRemoteSeekAt = DateTime.now();
            player.seekTo(expectedPos);
          }
          if (!next.isPlaying) {
            player.setPlaying(false);
          }
        });
      } else {
        player.updateQueueOrder(next.queue, currentIndex: next.currentIndex);
        if (player.isPlaying != next.isPlaying) {
          player.setPlaying(next.isPlaying);
        }
        if (player.isLoading || player.isBuffering) return;
        final driftMs =
            (player.position.inMilliseconds - expectedPos.inMilliseconds).abs();
        final seekCooldownPassed =
            DateTime.now().difference(_lastRemoteSeekAt).inSeconds >= 8;
        if (forceSeek || (driftMs > 5000 && seekCooldownPassed)) {
          _lastRemoteSeekAt = DateTime.now();
          player.seekTo(expectedPos);
        }
      }
    } finally {
      _applyingRemote = false;
    }
  }

  Map<String, dynamic> _decodeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {};
  }
}
