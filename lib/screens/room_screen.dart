import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/media_models.dart';
import '../services/auth_service.dart';
import '../services/player_service.dart';
import '../services/room_service.dart';
import '../widgets/progressive_artwork.dart';
import '../widgets/spotify_ui.dart';

Future<void> startListeningRoom(
  BuildContext context, {
  required String title,
  required List<Video> tracks,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  try {
    await RoomService.instance.createRoom(title: title, tracks: tracks);
    if (!navigator.mounted) return;
    navigator.push(MaterialPageRoute<void>(builder: (_) => const RoomScreen()));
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
      nav.push(MaterialPageRoute<void>(builder: (_) => const RoomScreen()));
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
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12.5),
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
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: spotifyBlack,
                          ),
                        )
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

class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  double? _draggingSeekMs;
  bool _handledEnded = false;

  @override
  void initState() {
    super.initState();
    RoomService.instance.addListener(_onRoomChanged);
  }

  @override
  void dispose() {
    RoomService.instance.removeListener(_onRoomChanged);
    super.dispose();
  }

  void _onRoomChanged() {
    if (!mounted || _handledEnded) return;
    final service = RoomService.instance;
    if (!service.inRoom) {
      _handledEnded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  String _formatDuration(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final mins = total ~/ 60;
    final secs = (total % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _copyRoomCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Copied room ID: $code')));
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

  Future<void> _confirmLeaveOrEnd(bool isOwner) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xff282828),
        title: Text(isOwner ? 'End room?' : 'Leave room?'),
        content: Text(
          isOwner
              ? 'This will disconnect all listeners and close the room.'
              : 'You will stop syncing playback with this room.',
          style: const TextStyle(color: spotifyMuted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: Text(isOwner ? 'End room' : 'Leave'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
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
          return const Scaffold(
            backgroundColor: spotifyBlack,
            body: Center(
              child: CircularProgressIndicator(color: spotifyGreen),
            ),
          );
        }

        final isOwner = RoomService.instance.isOwner;
        final currentTrack = room.currentTrack;
        final player = PlayerService.instance;
        final isBufferingOrLoading =
            player.currentVideo != null &&
            (player.isLoading || player.isBuffering);
        final totalMs = player.duration.inMilliseconds > 0
            ? player.duration.inMilliseconds.toDouble()
            : 1.0;
        final currentMs = (_draggingSeekMs ??
                (isOwner
                    ? player.position.inMilliseconds.toDouble()
                    : player.position.inMilliseconds.toDouble()))
            .clamp(0.0, totalMs);

        return Scaffold(
          backgroundColor: spotifyBlack,
          body: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: InkWell(
                            onTap: () => _copyRoomCode(room.code),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xff242424),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: spotifyGreen.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.graphic_eq,
                                    size: 15,
                                    color: spotifyGreen,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      room.code,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        letterSpacing: 1.5,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.copy_rounded,
                                    size: 14,
                                    color: spotifyMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xff242424),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.people_alt_rounded,
                                size: 15,
                                color: spotifyGreen,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${room.members.length}/${room.maxMembers}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _confirmLeaveOrEnd(isOwner),
                          tooltip: isOwner ? 'End room' : 'Leave room',
                          icon: Icon(
                            isOwner ? Icons.power_settings_new : Icons.logout,
                            color: Colors.redAccent,
                            size: 21,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xff25352c), Color(0xff181818)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 72,
                                height: 72,
                                child: currentTrack != null
                                    ? ProgressiveArtwork(
                                        url: currentTrack.resolvedArtworkUrl,
                                        fit: BoxFit.cover,
                                      )
                                    : Container(color: const Color(0xff282828)),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    room.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    currentTrack?.title ?? 'No track',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: spotifyGreen,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      if (isBufferingOrLoading) ...[
                                        const SizedBox(
                                          width: 11,
                                          height: 11,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.8,
                                            color: spotifyGreen,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Expanded(
                                        child: Text(
                                          isBufferingOrLoading
                                              ? 'Loading song...'
                                              : 'Host: ${room.ownerName} · ${isOwner ? 'You control playback' : 'Synced with host'}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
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
                          ],
                        ),
                        const SizedBox(height: 12),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: RoundSliderThumbShape(
                              enabledThumbRadius: isOwner ? 6 : 0,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 12,
                            ),
                            activeTrackColor: spotifyGreen,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.white,
                          ),
                          child: Slider(
                            value: currentMs,
                            min: 0,
                            max: totalMs,
                            onChanged: isOwner
                                ? (v) => setState(() => _draggingSeekMs = v)
                                : null,
                            onChangeEnd: isOwner
                                ? (v) {
                                    setState(() => _draggingSeekMs = null);
                                    RoomService.instance.ownerSeekTo(
                                      Duration(milliseconds: v.round()),
                                    );
                                  }
                                : null,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _formatDuration(
                                  Duration(milliseconds: currentMs.round()),
                                ),
                                style: const TextStyle(
                                  color: spotifyMuted,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                _formatDuration(player.duration),
                                style: const TextStyle(
                                  color: spotifyMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isOwner) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                onPressed: room.currentIndex > 0
                                    ? () => RoomService.instance.ownerPlayAt(
                                        room.currentIndex - 1,
                                      )
                                    : null,
                                icon: const Icon(
                                  Icons.skip_previous_rounded,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(width: 12),
                              FilledButton(
                                onPressed:
                                    RoomService.instance.ownerTogglePlayPause,
                                style: FilledButton.styleFrom(
                                  backgroundColor: spotifyGreen,
                                  foregroundColor: spotifyBlack,
                                  shape: const CircleBorder(),
                                  padding: const EdgeInsets.all(14),
                                ),
                                child: isBufferingOrLoading
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: spotifyBlack,
                                        ),
                                      )
                                    : Icon(
                                        player.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 28,
                                      ),
                              ),
                              const SizedBox(width: 12),
                              IconButton(
                                onPressed:
                                    room.currentIndex < room.queue.length - 1
                                    ? () => RoomService.instance.ownerPlayAt(
                                        room.currentIndex + 1,
                                      )
                                    : null,
                                icon: const Icon(
                                  Icons.skip_next_rounded,
                                  size: 32,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 14, 8),
                    child: Row(
                      children: [
                        Text(
                          'Room Queue (${room.queue.length})',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (isOwner)
                          TextButton.icon(
                            onPressed: _openAddSongSheet,
                            icon: const Icon(
                              Icons.add,
                              size: 18,
                              color: spotifyGreen,
                            ),
                            label: const Text(
                              'Add song',
                              style: TextStyle(
                                color: spotifyGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 120),
                  sliver: isOwner
                      ? SliverReorderableList(
                          itemCount: room.queue.length,
                          onReorderItem: (oldIndex, newIndex) async {
                            try {
                              await RoomService.instance.ownerReorderTrack(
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
                            return Material(
                              key: ValueKey('room_track_${track.id}_$i'),
                              color: Colors.transparent,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 2,
                                ),
                                onTap: () => RoomService.instance.ownerPlayAt(i),
                                leading: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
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
                                    color:
                                        isCurrent ? spotifyGreen : Colors.white,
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
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (room.queue.length > 1)
                                      IconButton(
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                          color: spotifyMuted,
                                          size: 20,
                                        ),
                                        onPressed: () async {
                                          try {
                                            await RoomService.instance
                                                .ownerRemoveTrack(i);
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
                                      ),
                                    ReorderableDragStartListener(
                                      index: i,
                                      child: const Padding(
                                        padding: EdgeInsets.all(6),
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
                      : SliverList.builder(
                          itemCount: room.queue.length,
                          itemBuilder: (context, i) {
                            final track = room.queue[i];
                            final isCurrent = i == room.currentIndex;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 2,
                              ),
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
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
                                  color:
                                      isCurrent ? spotifyGreen : Colors.white,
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
              ],
            ),
          ),
        );
      },
    );
  }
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
      final uri = Uri.parse(
        '$base/youtube/search',
      ).replace(queryParameters: {'q': q});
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
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(color: spotifyGreen),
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
