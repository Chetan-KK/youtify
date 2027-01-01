import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/media_models.dart';
import '../services/app_settings_service.dart';
import '../services/artwork_color_service.dart';
import '../services/favorites_service.dart';
import '../services/lyrics_service.dart';
import '../services/player_service.dart';
import '../services/room_service.dart';
import '../widgets/lyrics_view.dart';
import '../widgets/media_tiles.dart';
import '../widgets/playlist_sheets.dart';
import '../widgets/progressive_artwork.dart';
import '../widgets/spotify_ui.dart';
import 'room_screen.dart';

Future<void> showPlayerQueueSheet(BuildContext context, PlayerService player) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: const Color(0xff242424),
    showDragHandle: true,
    builder: (context) => _PlayerQueueSheet(player: player),
  );
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  static Route<void> route() => PageRouteBuilder<void>(
    opaque: false,
    pageBuilder: (_, _, _) => const PlayerScreen(),
    transitionsBuilder: (_, animation, _, child) {
      final offset = Tween<Offset>(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutCubic));
      return SlideTransition(position: animation.drive(offset), child: child);
    },
  );

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final _scrollController = ScrollController();
  double? _dragMs;
  double _dragOffsetY = 0;
  Color _bgColor = const Color(0xff2d4046);
  String? _lastColorUrl;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _ensureBgColor(String artworkUrl) {
    if (_lastColorUrl == artworkUrl) return;
    _lastColorUrl = artworkUrl;
    final cached = ArtworkColorService.instance.cached(artworkUrl);
    if (cached != null) {
      _bgColor = cached;
      return;
    }
    ArtworkColorService.instance.getDominantColor(artworkUrl).then((color) {
      if (mounted && _lastColorUrl == artworkUrl && _bgColor != color) {
        setState(() => _bgColor = color);
      }
    });
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 359999);
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      PlayerService.instance,
      FavoritesService.instance,
      AppSettingsService.instance,
    ]),
    builder: (context, _) {
      final player = PlayerService.instance;
      final video = player.currentVideo;
      if (video == null) {
        return const Scaffold(
          backgroundColor: spotifyBlack,
          body: SizedBox.shrink(),
        );
      }

      final isLiked = FavoritesService.instance.isFavorite(video.id);
      _ensureBgColor(video.resolvedArtworkUrl);
      final durationMs = player.duration.inMilliseconds;
      final currentMs = _dragMs ?? player.position.inMilliseconds.toDouble();
      final sliderMax = durationMs > 0 ? durationMs.toDouble() : 1.0;
      final sliderValue = currentMs.clamp(0.0, sliderMax);
      final displayPosition = Duration(milliseconds: sliderValue.round());
      final isUnavailable =
          player.errorCode != null &&
          const [101, 150, 152].contains(player.errorCode);

      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragUpdate: (details) {
          if (details.delta.dy > 0 || _dragOffsetY > 0) {
            setState(() {
              _dragOffsetY = (_dragOffsetY + details.delta.dy).clamp(
                0.0,
                double.infinity,
              );
            });
          }
        },
        onVerticalDragEnd: (details) {
          if (_dragOffsetY > 120 || details.velocity.pixelsPerSecond.dy > 600) {
            Navigator.of(context).pop();
          } else if (_dragOffsetY != 0) {
            setState(() => _dragOffsetY = 0);
          }
        },
        onVerticalDragCancel: () {
          if (_dragOffsetY != 0) {
            setState(() => _dragOffsetY = 0);
          }
        },
        child: Transform.translate(
          offset: Offset(0, _dragOffsetY),
          child: Scaffold(
            body: AnimatedContainer(
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _bgColor,
                    Color.lerp(_bgColor, spotifyBlack, 0.58)!,
                    spotifyBlack,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) => NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification is OverscrollNotification &&
                          notification.overscroll < 0 &&
                          _scrollController.hasClients &&
                          _scrollController.offset <= 0) {
                        setState(() {
                          _dragOffsetY = (_dragOffsetY - notification.overscroll)
                              .clamp(0.0, double.infinity);
                        });
                      } else if (notification is ScrollUpdateNotification &&
                          _dragOffsetY > 0 &&
                          notification.dragDetails != null) {
                        setState(() {
                          _dragOffsetY =
                              (_dragOffsetY + notification.dragDetails!.delta.dy)
                                  .clamp(0.0, double.infinity);
                        });
                      } else if (notification is ScrollEndNotification &&
                          _dragOffsetY > 0) {
                        final vy =
                            notification.dragDetails?.velocity.pixelsPerSecond.dy ??
                            0;
                        if (_dragOffsetY > 120 || vy > 500) {
                          Navigator.of(context).pop();
                        } else {
                          setState(() => _dragOffsetY = 0);
                        }
                      }
                      return false;
                    },
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
                    child: Column(
                      children: [
                        SizedBox(
                          height: (constraints.maxHeight - 88).clamp(
                            520.0,
                            920.0,
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    onPressed: () => Navigator.pop(context),
                                    icon: const Icon(
                                      Icons.keyboard_arrow_down,
                                      size: 32,
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      children: [
                                        Text(
                                          player.inPlaylist
                                              ? 'PLAYING FROM PLAYLIST'
                                              : 'PLAYING FROM YOUTIFY',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            letterSpacing: 1.2,
                                            color: spotifyMuted,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          player.queueTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () =>
                                        _showMore(context, video, isLiked),
                                    icon: const Icon(Icons.more_horiz),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              PulseEffect(
                                active: player.isLoading,
                                minOpacity: 0.65,
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black54,
                                          blurRadius: 28,
                                          offset: Offset(0, 14),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: ProgressiveArtwork(
                                        url: video.resolvedArtworkUrl,
                                        fallbackIconSize: 72,
                                        fallbackColor: spotifySurface,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (isUnavailable) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: spotifySurface,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.info_outline,
                                        size: 18,
                                        color: Colors.orangeAccent,
                                      ),
                                      const SizedBox(width: 8),
                                      const Expanded(
                                        child: Text(
                                          'Owner disabled in-app playback for this video.',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: spotifyMuted,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => launchUrl(
                                          Uri.https(
                                            'www.youtube.com',
                                            '/watch',
                                            {'v': video.id},
                                          ),
                                          mode: LaunchMode.externalApplication,
                                        ),
                                        child: const Text('YouTube'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const Spacer(),
                              if (AppSettingsService
                                  .instance
                                  .showLyricsBelowPoster)
                                Builder(
                                  builder: (context) {
                                    final lyrics = LyricsService.instance
                                        .cached(video.id);
                                    if (lyrics == null || !lyrics.isSynced) {
                                      return const SizedBox.shrink();
                                    }
                                    final idx = LyricsService.activeIndex(
                                      lyrics.lines,
                                      player.position,
                                    );
                                    if (idx < 0 ||
                                        idx >= lyrics.lines.length) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        child: Text(
                                          lyrics.lines[idx].text,
                                          key: ValueKey('${video.id}_$idx'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          video.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -.3,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          video.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: spotifyMuted,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () =>
                                        FavoritesService.instance.toggle(video),
                                    icon: Icon(
                                      isLiked
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      color: isLiked
                                          ? spotifyGreen
                                          : Colors.white,
                                      size: 28,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (player.isLoading)
                                    IgnorePointer(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(2),
                                        child: const LinearProgressIndicator(
                                          minHeight: 3,
                                          backgroundColor: Colors.white24,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                spotifyGreen,
                                              ),
                                        ),
                                      ),
                                    ),
                                  Builder(
                                    builder: (context) {
                                      final isRoomListener =
                                          RoomService.instance.inRoom &&
                                          !RoomService.instance.isOwner;
                                      final slider = SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          padding: EdgeInsets.zero,
                                          trackHeight: 3,
                                          thumbShape:
                                              const RoundSliderThumbShape(
                                                enabledThumbRadius: 6,
                                              ),
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                                overlayRadius: 12,
                                              ),
                                          activeTrackColor: isRoomListener
                                              ? spotifyGreen
                                              : Colors.white,
                                          inactiveTrackColor: Colors.white24,
                                          thumbColor: isRoomListener
                                              ? spotifyGreen
                                              : Colors.white,
                                        ),
                                        child: Slider(
                                          value: durationMs > 0
                                              ? sliderValue
                                              : 0,
                                          max: sliderMax,
                                          onChangeStart: isRoomListener
                                              ? null
                                              : durationMs > 0
                                              ? (value) => setState(
                                                  () => _dragMs = value,
                                                )
                                              : null,
                                          onChanged: isRoomListener
                                              ? (_) {}
                                              : durationMs > 0
                                              ? (value) => setState(
                                                  () => _dragMs = value,
                                                )
                                              : null,
                                          onChangeEnd: isRoomListener
                                              ? null
                                              : durationMs > 0
                                              ? (value) {
                                                  setState(
                                                    () => _dragMs = null,
                                                  );
                                                  player.seekTo(
                                                    Duration(
                                                      milliseconds: value
                                                          .round(),
                                                    ),
                                                  );
                                                }
                                              : null,
                                        ),
                                      );
                                      if (!isRoomListener) return slider;
                                      return GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          RoomService.instance
                                              .resumeListenerAtRoomPosition();
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Synced to live room position',
                                                ),
                                                duration: Duration(seconds: 1),
                                              ),
                                            );
                                        },
                                        child: AbsorbPointer(child: slider),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _formatDuration(displayPosition),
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
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  IconButton(
                                    onPressed: player.toggleShuffle,
                                    icon: SmartShuffleIcon(
                                      mode: player.shuffleMode,
                                      size: 24,
                                    ),
                                  ),
                                  Builder(
                                    builder: (context) {
                                      final isRoomListener =
                                          RoomService.instance.inRoom &&
                                          !RoomService.instance.isOwner;
                                      return IconButton(
                                        onPressed: isRoomListener
                                            ? () {
                                                ScaffoldMessenger.of(context)
                                                  ..hideCurrentSnackBar()
                                                  ..showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                        'Only the room host can change songs.',
                                                      ),
                                                    ),
                                                  );
                                              }
                                            : (player.canPrevious
                                                  ? player.previous
                                                  : null),
                                        iconSize: 40,
                                        color: isRoomListener
                                            ? Colors.white24
                                            : Colors.white,
                                        disabledColor: Colors.white24,
                                        icon: const Icon(Icons.skip_previous),
                                      );
                                    },
                                  ),
                                  PulseEffect(
                                    active: player.isLoading,
                                    minOpacity: 0.6,
                                    child: Container(
                                      width: 66,
                                      height: 66,
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                      ),
                                      child: IconButton(
                                        onPressed: player.togglePlayPause,
                                        iconSize: 38,
                                        color: spotifyBlack,
                                        icon: Icon(
                                          player.isPlaying
                                              ? Icons.pause
                                              : Icons.play_arrow,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Builder(
                                    builder: (context) {
                                      final isRoomListener =
                                          RoomService.instance.inRoom &&
                                          !RoomService.instance.isOwner;
                                      return IconButton(
                                        onPressed: isRoomListener
                                            ? () {
                                                ScaffoldMessenger.of(context)
                                                  ..hideCurrentSnackBar()
                                                  ..showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                        'Only the room host can change songs.',
                                                      ),
                                                    ),
                                                  );
                                              }
                                            : (player.canNext
                                                  ? player.next
                                                  : null),
                                        iconSize: 40,
                                        color: isRoomListener
                                            ? Colors.white24
                                            : Colors.white,
                                        disabledColor: Colors.white24,
                                        icon: const Icon(Icons.skip_next),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    onPressed: player.toggleRepeat,
                                    icon: Icon(
                                      player.isRepeatOne
                                          ? Icons.repeat_one
                                          : Icons.repeat,
                                      color: player.isRepeat
                                          ? spotifyGreen
                                          : Colors.white,
                                      size: 24,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  IconButton(
                                    onPressed: () => _showListeningOn(context),
                                    icon: const Icon(
                                      Icons.devices_outlined,
                                      color: spotifyMuted,
                                      size: 20,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: player.hasQueue
                                        ? () => _showQueue(context, player)
                                        : null,
                                    icon: Icon(
                                      Icons.queue_music,
                                      color: player.hasQueue
                                          ? Colors.white
                                          : Colors.white24,
                                      size: 22,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          height: 330,
                          decoration: BoxDecoration(
                            color: Color.lerp(_bgColor, Colors.black, 0.28),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  8,
                                  2,
                                ),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Lyrics',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  FullScreenLyricsScreen(
                                                    bgColor: Color.lerp(
                                                      _bgColor,
                                                      Colors.black,
                                                      0.18,
                                                    )!,
                                                  ),
                                            ),
                                          ),
                                      tooltip: 'Expand lyrics',
                                      icon: const Icon(
                                        Icons.open_in_full_rounded,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: SyncedLyricsList(
                                  video: video,
                                  position: player.position,
                                  canSeek:
                                      !(RoomService.instance.inRoom &&
                                          !RoomService.instance.isOwner),
                                  onSeek: player.seekTo,
                                  compact: true,
                                  autoScroll: false,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                    ),
                  ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  void _showQueue(BuildContext context, PlayerService player) {
    showPlayerQueueSheet(context, player);
  }

  void _showMore(BuildContext context, Video video, bool isLiked) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                isLiked ? Icons.favorite : Icons.favorite_border,
                color: isLiked ? spotifyGreen : Colors.white,
              ),
              title: Text(
                isLiked ? 'Remove from Liked Songs' : 'Add to Liked Songs',
              ),
              onTap: () {
                FavoritesService.instance.toggle(video);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add),
              title: const Text('Add to playlist'),
              onTap: () {
                Navigator.pop(context);
                showAddToPlaylistSheet(this.context, video);
              },
            ),
            ListTile(
              leading: const Icon(Icons.queue_music),
              title: Text(
                RoomService.instance.canAddToQueue
                    ? 'Add to room queue'
                    : 'Add to queue',
              ),
              onTap: () async {
                Navigator.pop(context);
                final messenger = ScaffoldMessenger.of(this.context);
                if (RoomService.instance.canAddToQueue) {
                  try {
                    await RoomService.instance.addTrack(video);
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text('Added "${video.title}" to room queue'),
                        ),
                      );
                  } on RoomException catch (e) {
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(e.message)));
                  } catch (_) {
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text('Could not add song to room queue.'),
                        ),
                      );
                  }
                  return;
                }
                PlayerService.instance.addToQueue(video);
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text('Added "${video.title}" to queue')),
                  );
              },
            ),
            StartInRoomTile(
              title: PlayerService.instance.queueTitle.isNotEmpty
                  ? PlayerService.instance.queueTitle
                  : video.title,
              tracks: PlayerService.instance.queue.isNotEmpty
                  ? PlayerService.instance.queue
                  : [video],
              hostContext: this.context,
              onBeforeStart: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new),
              title: const Text('Watch on YouTube'),
              onTap: () {
                Navigator.pop(context);
                launchUrl(
                  Uri.https('www.youtube.com', '/watch', {'v': video.id}),
                  mode: LaunchMode.externalApplication,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showListeningOn(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (context) => const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Listening on',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 18),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.phone_android, color: spotifyGreen),
                title: Text(
                  'This device',
                  style: TextStyle(
                    color: spotifyGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  'Playing via Youtify',
                  style: TextStyle(color: spotifyMuted, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerQueueSheet extends StatefulWidget {
  const _PlayerQueueSheet({required this.player});

  final PlayerService player;

  @override
  State<_PlayerQueueSheet> createState() => _PlayerQueueSheetState();
}

class _PlayerQueueSheetState extends State<_PlayerQueueSheet> {
  static const double _itemExtent = 72.0;
  late final ScrollController _scrollController = ScrollController(
    initialScrollOffset: widget.player.currentIndex > 0
        ? widget.player.currentIndex * _itemExtent
        : 0.0,
  );

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.player,
    builder: (context, _) {
      final player = widget.player;
      return SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Playing from ${player.queueTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (player.manualQueueCount > 0 &&
                      (!RoomService.instance.inRoom ||
                          RoomService.instance.isOwner)) ...[
                    const SizedBox(width: 10),
                    TextButton(
                      onPressed: () {
                        if (RoomService.instance.inRoom &&
                            RoomService.instance.isOwner) {
                          RoomService.instance.clearQueuedTracks();
                        } else {
                          player.clearManualQueue();
                        }
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xff2a2a2a),
                        foregroundColor: Colors.redAccent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Clear',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Colors.redAccent,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                itemExtent: _itemExtent,
                itemCount: player.queue.length,
                itemBuilder: (context, index) {
                  final item = player.queue[index];
                  final isCurrent = index == player.currentIndex;
                  final isManualQueue =
                      index > player.currentIndex &&
                      index <= player.currentIndex + player.manualQueueCount;
                  return SwipeToQueueTile(
                    onQueue: () async {
                      if (RoomService.instance.canAddToQueue) {
                        try {
                          await RoomService.instance.addTrack(item);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Added "${item.title}" to room queue',
                                ),
                              ),
                            );
                        } on RoomException catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text(e.message)));
                        }
                        return;
                      }
                      player.addToQueue(item);
                    },
                    onRemove: isCurrent
                        ? null
                        : RoomService.instance.inRoom
                        ? (RoomService.instance.canModifyTrack(item, index)
                              ? () async {
                                  try {
                                    await RoomService.instance.removeTrack(
                                      index,
                                    );
                                  } on RoomException catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(content: Text(e.message)),
                                      );
                                  }
                                }
                              : null)
                        : () => player.removeFromQueue(index),
                    child: ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: ProgressiveArtwork(
                          url: item.resolvedArtworkUrl,
                          width: 44,
                          height: 44,
                          loadHd: false,
                          fallbackIconSize: 20,
                        ),
                      ),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isCurrent ? spotifyGreen : Colors.white,
                          fontWeight: isCurrent
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        isManualQueue
                            ? '${item.artist} • In queue'
                            : item.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isManualQueue ? spotifyGreen : spotifyMuted,
                          fontSize: 11,
                        ),
                      ),
                      trailing: SizedBox(
                        width: 40,
                        height: 40,
                        child: isCurrent
                            ? Center(
                                child: PlayingBarsIcon(
                                  playing: player.isPlaying,
                                  color: spotifyGreen,
                                  size: 18,
                                ),
                              )
                            : IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 40,
                                  minHeight: 40,
                                ),
                                onPressed: () => player.removeFromQueue(index),
                                icon: const Icon(
                                  Icons.close,
                                  color: spotifyMuted,
                                  size: 18,
                                ),
                                tooltip: 'Remove from queue',
                              ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        player.playFromQueueIndex(index);
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}
