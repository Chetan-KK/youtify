import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/media_models.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../services/player_service.dart';
import '../services/room_service.dart';
import '../widgets/media_tiles.dart';
import '../widgets/progressive_artwork.dart';
import '../widgets/spotify_ui.dart';
import 'auth_screens.dart';

Future<bool> showIncomingRoomInviteSheet(
  BuildContext context, {
  required String senderName,
  required String roomTitle,
  required String roomCode,
  required Future<bool> Function() onJoin,
}) async {
  var joining = false;
  final joined = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    backgroundColor: const Color(0xff1e1e1e),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: const Color(0xff4a4a4a),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                children: [
                  ProfileAvatar(
                    initials: senderName.isNotEmpty
                        ? senderName[0].toUpperCase()
                        : '?',
                    radius: 24,
                    fontSize: 18,
                    backgroundColor: spotifyGreen,
                    foregroundColor: spotifyBlack,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$senderName invited you to a Room',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          roomTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: spotifyMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xff282828),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.headphones_rounded,
                      size: 16,
                      color: spotifyGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Room ID: $roomCode',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: joining
                          ? null
                          : () => Navigator.of(sheetCtx).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Not now',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: joining
                          ? null
                          : () async {
                              setSheetState(() => joining = true);
                              try {
                                final ok = await onJoin();
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop(ok);
                                }
                              } finally {
                                if (sheetCtx.mounted) {
                                  setSheetState(() => joining = false);
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: spotifyGreen,
                        disabledBackgroundColor: spotifyGreen.withValues(
                          alpha: 0.7,
                        ),
                        foregroundColor: spotifyBlack,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: joining
                          ? const SpotifyButtonLoader(
                              size: 18,
                              strokeWidth: 2.2,
                            )
                          : const Text(
                              'Join room',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return joined == true;
}

class StartInRoomTile extends StatelessWidget {
  const StartInRoomTile({
    super.key,
    required this.title,
    required this.tracks,
    required this.hostContext,
    this.onBeforeStart,
    this.emptySubtitle,
    this.isLoading = false,
  });

  final String title;
  final List<Video> tracks;
  final BuildContext hostContext;
  final VoidCallback? onBeforeStart;
  final String? emptySubtitle;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([AuthService.instance, RoomService.instance]),
      builder: (context, _) {
        final inRoom = RoomService.instance.inRoom;
        final isAuthed = AuthService.instance.isAuthenticated;
        final hasTracks = tracks.isNotEmpty;
        final loadingTracks = isLoading && !hasTracks;
        final enabled = !inRoom && (!isAuthed || hasTracks);
        String? subtitleText;
        if (inRoom) {
          subtitleText = 'Already in a room';
        } else if (!isAuthed) {
          subtitleText = 'Log in to start a room';
        } else if (loadingTracks) {
          subtitleText = 'Loading songs...';
        } else if (!hasTracks) {
          subtitleText = emptySubtitle;
        }
        return ListTile(
          enabled: enabled,
          leading: const Icon(Icons.meeting_room_outlined),
          title: const Text('Start in a room'),
          subtitle: subtitleText != null
              ? Text(
                  subtitleText,
                  style: const TextStyle(color: spotifyMuted, fontSize: 12),
                )
              : null,
          trailing: !inRoom && isAuthed && loadingTracks
              ? const SpotifyLoader(size: 16, strokeWidth: 2)
              : null,
          onTap: enabled
              ? () {
                  onBeforeStart?.call();
                  if (!isAuthed) {
                    Navigator.of(hostContext, rootNavigator: true).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AccountAccessScreen(),
                      ),
                    );
                    return;
                  }
                  startListeningRoom(hostContext, title: title, tracks: tracks);
                }
              : null,
        );
      },
    );
  }
}

Future<void> startListeningRoom(
  BuildContext context, {
  required String title,
  required List<Video> tracks,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  try {
    final created = await RoomService.instance.createRoom(
      title: title,
      tracks: tracks,
    );
    if (!navigator.mounted) return;
    showRoomSheet(navigator.context);
    await showInviteRoomSheet(navigator.context, created);
  } on RoomException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Could not create room.')));
  }
}

Future<void> showInviteRoomSheet(BuildContext context, RoomState room) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xff1e1e1e),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) =>
        _RoomInviteSheet(roomCode: room.code, parentContext: context),
  );
}

class _RoomInviteSheet extends StatefulWidget {
  const _RoomInviteSheet({required this.roomCode, required this.parentContext});

  final String roomCode;
  final BuildContext parentContext;

  @override
  State<_RoomInviteSheet> createState() => _RoomInviteSheetState();
}

class _RoomInviteSheetState extends State<_RoomInviteSheet> {
  final Set<String> _sendingIds = {};
  final Set<String> _invitedIds = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    if (AuthService.instance.isAuthenticated) {
      FriendsService.instance.load();
    }
  }

  Future<void> _invite(FriendUser friend) async {
    if (_sendingIds.contains(friend.id) || _invitedIds.contains(friend.id)) {
      return;
    }
    setState(() {
      _sendingIds.add(friend.id);
      _error = null;
    });
    try {
      await RoomService.instance.inviteFriend(friend.id);
      if (!mounted) return;
      setState(() => _invitedIds.add(friend.id));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('RoomException: ', '');
      });
    } finally {
      if (mounted) setState(() => _sendingIds.remove(friend.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          child: AnimatedBuilder(
            animation: FriendsService.instance,
            builder: (context, _) {
              final friends = FriendsService.instance.friends;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Invite friends to your Room',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: FilledButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: widget.roomCode),
                        );
                        if (!context.mounted) return;
                        Navigator.pop(context);
                        ScaffoldMessenger.of(widget.parentContext)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                'Copied room code: ${widget.roomCode}',
                              ),
                            ),
                          );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(
                        'Copy code · ${widget.roomCode}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          letterSpacing: 0.6,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: spotifyGreen,
                        foregroundColor: spotifyBlack,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 13,
                        ),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                  if (friends.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    const Divider(color: Colors.white12, height: 1),
                    const SizedBox(height: 14),
                    const Text(
                      'Invite friends',
                      style: TextStyle(
                        color: spotifyMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.32,
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: friends.length,
                        itemBuilder: (context, i) {
                          final friend = friends[i];
                          final sending = _sendingIds.contains(friend.id);
                          final invited = _invitedIds.contains(friend.id);
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: ProfileAvatar(
                              avatarUrl: friend.avatarUrl,
                              initials: friend.initials,
                              radius: 19,
                            ),
                            title: Text(
                              friend.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            trailing: FilledButton(
                              onPressed: (sending || invited)
                                  ? null
                                  : () => _invite(friend),
                              style: FilledButton.styleFrom(
                                backgroundColor: invited
                                    ? spotifySurface
                                    : spotifyGreen,
                                disabledBackgroundColor: invited
                                    ? spotifySurface
                                    : spotifyGreen.withValues(alpha: 0.6),
                                foregroundColor: invited
                                    ? spotifyMuted
                                    : spotifyBlack,
                                disabledForegroundColor: spotifyMuted,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                minimumSize: const Size(74, 32),
                                shape: const StadiumBorder(),
                              ),
                              child: sending
                                  ? const SpotifyButtonLoader(
                                      size: 14,
                                      strokeWidth: 2,
                                    )
                                  : Text(
                                      invited ? 'Invited' : 'Invite',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

Future<void> showJoinRoomDialog(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xff1e1e1e),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => const _JoinRoomSheet(),
  );
}

Future<void> showRoomSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xff161616),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => const FractionallySizedBox(
      heightFactor: 0.92,
      child: _RoomPanelSheet(),
    ),
  );
}

class _JoinRoomSheet extends StatefulWidget {
  const _JoinRoomSheet();

  @override
  State<_JoinRoomSheet> createState() => _JoinRoomSheetState();
}

class _JoinRoomSheetState extends State<_JoinRoomSheet> {
  final _controller = TextEditingController();
  String? _error;
  bool _joining = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      await RoomService.instance.joinRoom(_controller.text);
      if (!mounted) return;
      final nav = Navigator.of(context, rootNavigator: true);
      Navigator.pop(context);
      showRoomSheet(nav.context);
    } on RoomException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _joining = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not join room.';
          _joining = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Join a room',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Enter the 7-character room ID shared by the host.',
            textAlign: TextAlign.center,
            style: TextStyle(color: spotifyMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_joining,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            maxLength: 7,
            onSubmitted: (_) => _joining ? null : _join(),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
              fontSize: 20,
            ),
            decoration: const InputDecoration(
              hintText: 'A7K9M2X',
              hintStyle: TextStyle(color: Colors.white38, letterSpacing: 3),
              counterText: '',
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.white38),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: spotifyGreen, width: 2),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.orangeAccent,
                fontSize: 12.5,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _joining ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _joining ? null : _join,
                  style: FilledButton.styleFrom(
                    backgroundColor: spotifyGreen,
                    foregroundColor: spotifyBlack,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const StadiumBorder(),
                  ),
                  child: _joining
                      ? const SpotifyButtonLoader(size: 18, strokeWidth: 2)
                      : const Text(
                          'Join',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoomPanelSheet extends StatefulWidget {
  const _RoomPanelSheet();

  @override
  State<_RoomPanelSheet> createState() => _RoomPanelSheetState();
}

class _RoomPanelSheetState extends State<_RoomPanelSheet> {
  static const double _queueItemExtent = 72.0;
  bool _editing = false;
  bool _handledEnded = false;
  late final ScrollController _queueScrollController = ScrollController(
    initialScrollOffset: (RoomService.instance.room?.currentIndex ?? 0) > 0
        ? (RoomService.instance.room!.currentIndex * _queueItemExtent)
        : 0.0,
  );

  @override
  void initState() {
    super.initState();
    RoomService.instance.addListener(_onRoomChanged);
  }

  @override
  void dispose() {
    _queueScrollController.dispose();
    RoomService.instance.removeListener(_onRoomChanged);
    super.dispose();
  }

  void _onRoomChanged() {
    if (!mounted || _handledEnded) return;
    if (!RoomService.instance.inRoom) {
      _handledEnded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  Future<void> _openAddSongSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xff1e1e1e),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => const _RoomAddSongSheet(),
    );
  }

  Future<void> _openRoomSettingsSheet(RoomState room) async {
    var shared = room.isShared;
    var updating = false;
    var smartShuffling = false;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xff1e1e1e),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xff4a4a4a),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Text(
                  'Room settings',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: spotifyGreen,
                  title: const Text(
                    'Shared Room Queue',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  subtitle: const Text(
                    'Anyone in this room can add songs and manage their own tracks. Only the host controls playback.',
                    style: TextStyle(color: spotifyMuted, fontSize: 12.5),
                  ),
                  secondary: updating
                      ? const SpotifyLoader(size: 18, strokeWidth: 2)
                      : Icon(
                          Icons.group_add_rounded,
                          color: shared ? spotifyGreen : spotifyMuted,
                        ),
                  value: shared,
                  onChanged: updating
                      ? null
                      : (next) async {
                          setSheetState(() {
                            shared = next;
                            updating = true;
                          });
                          try {
                            await RoomService.instance.toggleSharedMode(next);
                          } on RoomException catch (e) {
                            setSheetState(() => shared = !next);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(content: Text(e.message)));
                          } catch (_) {
                            setSheetState(() => shared = !next);
                          } finally {
                            if (sheetCtx.mounted) {
                              setSheetState(() => updating = false);
                            }
                          }
                        },
                ),
                const SizedBox(height: 4),
                Builder(
                  builder: (context) {
                    final currentTrack = room.currentTrack;
                    final canSmartShuffle =
                        !shared && currentTrack != null && !smartShuffling;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      enabled: !shared && currentTrack != null,
                      leading: smartShuffling
                          ? const SpotifyLoader(size: 18, strokeWidth: 2)
                          : Icon(
                              Icons.auto_awesome,
                              color: (!shared && currentTrack != null)
                                  ? spotifyGreen
                                  : spotifyMuted,
                            ),
                      title: Text(
                        'Smart shuffle by current song',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: (!shared && currentTrack != null)
                              ? Colors.white
                              : spotifyMuted,
                        ),
                      ),
                      subtitle: Text(
                        shared
                            ? 'Not available in Shared Room mode.'
                            : currentTrack == null
                            ? 'Play a song first to generate recommendations.'
                            : 'Update room queue with songs like "${currentTrack.title}".',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: spotifyMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      onTap: !canSmartShuffle
                          ? null
                          : () async {
                              setSheetState(() => smartShuffling = true);
                              try {
                                final recommended = await PlayerService.instance
                                    .fetchRelatedTracks(currentTrack.id);
                                if (recommended.isEmpty) {
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(this.context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Could not load recommendations right now.',
                                        ),
                                      ),
                                    );
                                  return;
                                }
                                await RoomService.instance
                                    .ownerAppendRecommendations(
                                      currentTrack.id,
                                      recommended,
                                    );
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop();
                                }
                                if (!mounted) return;
                                ScaffoldMessenger.of(this.context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Updated room queue with songs like "${currentTrack.title}"',
                                      ),
                                    ),
                                  );
                              } finally {
                                if (sheetCtx.mounted) {
                                  setSheetState(() => smartShuffling = false);
                                }
                              }
                            },
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLeaveOrEnd(bool isOwner) async {
    final confirmed = await showAppConfirmSheet(
      context,
      title: isOwner ? 'End room?' : 'Leave room?',
      message: isOwner
          ? 'This will disconnect all listeners and close the room.'
          : 'You will stop syncing playback with this room.',
      confirmLabel: isOwner ? 'End' : 'Leave',
      destructive: true,
    );
    if (confirmed) {
      await RoomService.instance.leaveRoom();
      if (mounted) Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        RoomService.instance,
        PlayerService.instance,
      ]),
      builder: (context, _) {
        final room = RoomService.instance.room;
        if (room == null) {
          return const Center(child: SpotifyLoader(size: 28));
        }

        final isOwner = RoomService.instance.isOwner;
        final player = PlayerService.instance;
        final isBufferingOrLoading =
            player.currentVideo != null &&
            (player.isLoading || player.isBuffering);

        return SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${room.ownerName}'s Room",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        InkWell(
                          onTap: () => showInviteRoomSheet(context, room),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: Color(0xff2c2c2c),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.add,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            children: [
                              for (var i = 0; i < room.members.length; i++)
                                Transform.translate(
                                  offset: Offset(i * -8.0, 0),
                                  child: Tooltip(
                                    message: room.members[i].name,
                                    child: ProfileAvatar(
                                      avatarUrl:
                                          room.members[i].avatarUrl ??
                                          (room.members[i].id ==
                                                  AuthService
                                                      .instance
                                                      .currentUser
                                                      ?.id
                                              ? AuthService
                                                    .instance
                                                    .currentUser
                                                    ?.avatarUrl
                                              : null),
                                      initials: room.members[i].name.isNotEmpty
                                          ? room.members[i].name[0]
                                                .toUpperCase()
                                          : '?',
                                      radius: 16,
                                      fontSize: 12,
                                      backgroundColor: room.members[i].isOwner
                                          ? spotifyGreen
                                          : const Color(0xff444444),
                                      foregroundColor: room.members[i].isOwner
                                          ? spotifyBlack
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                              if (room.members.length > 1)
                                Transform.translate(
                                  offset: Offset(
                                    (room.members.length - 1) * -6.0,
                                    0,
                                  ),
                                  child: Text(
                                    '${room.members.length}/${room.maxMembers}',
                                    style: const TextStyle(
                                      color: spotifyMuted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (isOwner) ...[
                          InkWell(
                            onTap: () => _openRoomSettingsSheet(room),
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: room.isShared
                                    ? spotifyGreen.withValues(alpha: 0.18)
                                    : const Color(0xff2c2c2c),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.settings_outlined,
                                size: 19,
                                color: room.isShared
                                    ? spotifyGreen
                                    : Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        TextButton(
                          onPressed: () => _confirmLeaveOrEnd(isOwner),
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xff2a2a2a),
                            foregroundColor: Colors.redAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            isOwner ? 'End' : 'Leave',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(color: Color(0xff282828), height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Queue',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              if (isBufferingOrLoading) ...[
                                const SpotifyLoader(size: 11, strokeWidth: 1.8),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  isBufferingOrLoading
                                      ? 'Loading song...'
                                      : room.queue.isEmpty
                                      ? 'Shared queue • No songs yet'
                                      : room.isShared
                                      ? 'Shared • Playing ${room.title}'
                                      : 'Playing ${room.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: isBufferingOrLoading
                                        ? spotifyGreen
                                        : spotifyMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (isOwner && RoomService.instance.hasQueuedTracks) ...[
                      TextButton(
                        onPressed: () =>
                            RoomService.instance.clearQueuedTracks(),
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xff2a2a2a),
                          foregroundColor: Colors.redAccent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          minimumSize: Size.zero,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'Clear',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (room.queue.isNotEmpty &&
                        (isOwner ||
                            (room.isShared &&
                                room.queue.any(
                                  (t) =>
                                      t.addedById ==
                                      RoomService.instance.currentMemberId,
                                ))))
                      TextButton(
                        onPressed: () => setState(() => _editing = !_editing),
                        style: TextButton.styleFrom(
                          backgroundColor: _editing
                              ? spotifyGreen.withValues(alpha: 0.2)
                              : const Color(0xff2a2a2a),
                          foregroundColor: _editing
                              ? spotifyGreen
                              : Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 7,
                          ),
                          minimumSize: Size.zero,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          _editing ? 'Done' : 'Edit',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: room.queue.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.queue_music_rounded,
                                size: 48,
                                color: spotifyMuted,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Start playing songs or add to queue',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Anyone in this shared room can add songs and manage their own picks.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: spotifyMuted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: _openAddSongSheet,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: spotifyGreen,
                                  foregroundColor: spotifyBlack,
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 10,
                                  ),
                                ),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text(
                                  'Add songs',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : (isOwner || room.isShared)
                    ? ReorderableListView.builder(
                        scrollController: _queueScrollController,
                        itemExtent: _queueItemExtent,
                        buildDefaultDragHandles: false,
                        itemCount: room.queue.length,
                        onReorderItem: (oldIndex, newIndex) async {
                          try {
                            await RoomService.instance.reorderTrack(
                              oldIndex,
                              newIndex,
                            );
                          } on RoomException catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(content: Text(e.message)),
                              );
                          }
                        },
                        itemBuilder: (context, i) {
                          final track = room.queue[i];
                          final isCurrent = i == room.currentIndex;
                          final canModify = RoomService.instance.canModifyTrack(
                            track,
                            i,
                          );
                          final adderMember =
                              room.isShared && track.addedById != null
                              ? room.members
                                    .where((m) => m.id == track.addedById)
                                    .firstOrNull
                              : null;
                          final adderName =
                              adderMember?.name ?? track.addedByName ?? '';
                          final adderAvatarUrl =
                              adderMember?.avatarUrl ??
                              (track.addedById != null &&
                                      track.addedById ==
                                          AuthService.instance.currentUser?.id
                                  ? AuthService.instance.currentUser?.avatarUrl
                                  : null);
                          return Material(
                            key: ValueKey('room_track_${track.id}_$i'),
                            color: Colors.transparent,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 2,
                              ),
                              onTap: isOwner
                                  ? () => RoomService.instance.ownerPlayAt(i)
                                  : null,
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: SizedBox(
                                  width: 46,
                                  height: 46,
                                  child: ProgressiveArtwork(
                                    url: track.resolvedArtworkUrl,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              title: Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: isCurrent
                                      ? spotifyGreen
                                      : Colors.white,
                                ),
                              ),
                              subtitle: room.isShared && adderName.isNotEmpty
                                  ? Row(
                                      children: [
                                        Tooltip(
                                          message: 'Added by $adderName',
                                          child: ProfileAvatar(
                                            avatarUrl: adderAvatarUrl,
                                            initials: adderName[0].toUpperCase(),
                                            radius: 8,
                                            fontSize: 9,
                                            backgroundColor:
                                                adderMember?.isOwner == true
                                                ? spotifyGreen
                                                : const Color(0xff444444),
                                            foregroundColor:
                                                adderMember?.isOwner == true
                                                ? spotifyBlack
                                                : Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            '${track.artist} • $adderName',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: spotifyMuted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      track.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: spotifyMuted,
                                      ),
                                    ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_editing &&
                                      canModify &&
                                      room.queue.length > 1)
                                    IconButton(
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                        color: Colors.redAccent,
                                        size: 20,
                                      ),
                                      onPressed: () async {
                                        try {
                                          await RoomService.instance
                                              .removeTrack(i);
                                        } on RoomException catch (e) {
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              SnackBar(
                                                content: Text(e.message),
                                              ),
                                            );
                                        }
                                      },
                                    )
                                  else if (isCurrent)
                                    isOwner
                                        ? InkWell(
                                            onTap: RoomService
                                                .instance
                                                .ownerTogglePlayPause,
                                            customBorder: const CircleBorder(),
                                            child: Container(
                                              width: 34,
                                              height: 34,
                                              decoration: const BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                              ),
                                              alignment: Alignment.center,
                                              child: isBufferingOrLoading
                                                  ? const SpotifyButtonLoader(
                                                      size: 16,
                                                      strokeWidth: 2,
                                                    )
                                                  : Icon(
                                                      player.isPlaying
                                                          ? Icons.pause_rounded
                                                          : Icons
                                                                .play_arrow_rounded,
                                                      color: spotifyBlack,
                                                      size: 20,
                                                    ),
                                            ),
                                          )
                                        : const Icon(
                                            Icons.graphic_eq,
                                            color: spotifyGreen,
                                            size: 20,
                                          ),
                                  if (isOwner)
                                    ReorderableDragStartListener(
                                      index: i,
                                      child: const Padding(
                                        padding: EdgeInsets.only(left: 8),
                                        child: Icon(
                                          Icons.drag_handle,
                                          color: spotifyMuted,
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      )
                    : ListView.builder(
                        controller: _queueScrollController,
                        itemExtent: _queueItemExtent,
                        itemCount: room.queue.length,
                        itemBuilder: (context, i) {
                          final track = room.queue[i];
                          final isCurrent = i == room.currentIndex;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 2,
                            ),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: SizedBox(
                                width: 46,
                                height: 46,
                                child: ProgressiveArtwork(
                                  url: track.resolvedArtworkUrl,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            title: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isCurrent ? spotifyGreen : Colors.white,
                              ),
                            ),
                            subtitle: Text(
                              track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: spotifyMuted,
                              ),
                            ),
                            trailing: isCurrent
                                ? const Icon(
                                    Icons.graphic_eq,
                                    color: spotifyGreen,
                                    size: 20,
                                  )
                                : null,
                          );
                        },
                      ),
              ),
              if (isOwner)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: _RoomBottomTile(
                          icon: Icons.shuffle,
                          label: 'Shuffle',
                          active: player.isShuffle,
                          onTap: player.toggleShuffle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _RoomBottomTile(
                          icon: player.isRepeatOne
                              ? Icons.repeat_one
                              : Icons.repeat,
                          label: player.isRepeatOne ? 'Repeat 1' : 'Repeat',
                          active: player.isRepeat,
                          onTap: player.toggleRepeat,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _RoomBottomTile(
                          icon: Icons.add_circle_outline,
                          label: 'Add songs',
                          active: false,
                          onTap: _openAddSongSheet,
                        ),
                      ),
                    ],
                  ),
                )
              else if (room.isShared)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: _RoomBottomTile(
                          icon: Icons.add_circle_outline,
                          label: 'Add songs',
                          active: false,
                          onTap: _openAddSongSheet,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RoomBottomTile extends StatelessWidget {
  const _RoomBottomTile({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff262626),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: active ? spotifyGreen : Colors.white,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: active ? spotifyGreen : Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RoomAddSongSheet extends StatefulWidget {
  const _RoomAddSongSheet();

  @override
  State<_RoomAddSongSheet> createState() => _RoomAddSongSheetState();
}

class _RoomAddSongSheetState extends State<_RoomAddSongSheet> {
  final _controller = TextEditingController();
  List<Video> _results = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _controller.text.trim();
    if (q.isEmpty) return;
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final uri = Uri.parse('$base/youtube/search')
          .replace(queryParameters: {'q': q});
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('Search failed (${response.statusCode}).');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final found = (data['videos'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(Video.fromJson)
          .where((v) => v.id.isNotEmpty)
          .toList();
      if (mounted) setState(() => _results = found);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final availableHeight =
        (MediaQuery.sizeOf(context).height - bottomInset) * 0.7;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: availableHeight > 240 ? availableHeight : 240,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Add song to room',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  hintText: 'Search songs...',
                  hintStyle: const TextStyle(color: spotifyMuted),
                  filled: true,
                  fillColor: const Color(0xff282828),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: IconButton(
                    onPressed: _search,
                    icon: const Icon(Icons.search, color: spotifyGreen),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (_loading)
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: 5,
                    itemBuilder: (_, _) => const TrackSkeletonRow(),
                  ),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.orangeAccent),
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _results.length,
                    itemBuilder: (context, i) {
                      final track = _results[i];
                      return ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: ProgressiveArtwork(
                              url: track.resolvedArtworkUrl,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: spotifyMuted,
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.add_circle_outline,
                            color: spotifyGreen,
                          ),
                          onPressed: () async {
                            try {
                              await RoomService.instance.ownerAddTrack(track);
                              if (!context.mounted) return;
                              Navigator.pop(context);
                            } on RoomException catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(content: Text(e.message)),
                                );
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
