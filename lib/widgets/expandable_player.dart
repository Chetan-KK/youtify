import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/media_models.dart';
import '../services/favorites_service.dart';
import '../services/player_service.dart';
import 'progressive_artwork.dart';
import 'spotify_ui.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class ExpandablePlayerController extends ChangeNotifier {
  ExpandablePlayerController._();
  static final instance = ExpandablePlayerController._();

  AnimationController? _anim;
  Rect? _miniRect;

  void _attach(AnimationController anim) {
    if (_anim == anim) return;
    _anim?.removeListener(_onAnimTick);
    _anim = anim;
    _anim!.addListener(_onAnimTick);
  }

  void _detach(AnimationController anim) {
    if (_anim == anim) {
      _anim?.removeListener(_onAnimTick);
      _anim = null;
    }
  }

  void _onAnimTick() {
    notifyListeners();
  }

  double get value => _anim?.value ?? 0.0;
  bool get isOverlayVisible => value > 0.001;
  bool get isExpanded => value >= 0.99;

  void open(Rect miniRect) {
    _miniRect = miniRect;
    _anim?.forward();
  }

  void close() {
    _anim?.reverse();
  }

  void startDrag(Rect miniRect) {
    _miniRect = miniRect;
  }

  void updateDrag(double deltaY, double screenHeight) {
    final anim = _anim;
    if (anim == null || screenHeight <= 0) return;
    anim.value = (anim.value - deltaY / screenHeight).clamp(0.0, 1.0);
  }

  void endDrag(double velocity) {
    final anim = _anim;
    if (anim == null) return;
    if (velocity < -450) {
      anim.forward();
    } else if (velocity > 450) {
      anim.reverse();
    } else if (anim.value > 0.4) {
      anim.forward();
    } else {
      anim.reverse();
    }
  }
}

class ExpandablePlayerOverlay extends StatefulWidget {
  const ExpandablePlayerOverlay({super.key});

  @override
  State<ExpandablePlayerOverlay> createState() =>
      _ExpandablePlayerOverlayState();
}

class _ExpandablePlayerOverlayState extends State<ExpandablePlayerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );

  double? _dragMs;

  @override
  void initState() {
    super.initState();
    ExpandablePlayerController.instance._attach(_controller);
  }

  @override
  void dispose() {
    ExpandablePlayerController.instance._detach(_controller);
    _controller.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 359999);
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _controller,
        PlayerService.instance,
        FavoritesService.instance,
      ]),
      builder: (context, _) {
        final t = _controller.value;
        final player = PlayerService.instance;
        final video = player.currentVideo;
        if (t <= 0.001 || video == null) {
          return const SizedBox.shrink();
        }

        final media = MediaQuery.of(context);
        final screenSize = media.size;
        final topPad = media.padding.top;
        final bottomPad = media.padding.bottom;

        final miniRect =
            ExpandablePlayerController.instance._miniRect ??
            Rect.fromLTWH(
              8,
              screenSize.height - bottomPad - 124,
              screenSize.width - 16,
              56,
            );
        final fullRect = Offset.zero & screenSize;
        final currentRect = Rect.lerp(miniRect, fullRect, t)!;

        final miniArtRect = Rect.fromLTWH(
          miniRect.left + 8,
          miniRect.top + 7,
          42,
          42,
        );
        final artSize = (screenSize.width - 44).clamp(180.0, 360.0);
        final availableMiddle = (screenSize.height - topPad - bottomPad - 390)
            .clamp(artSize, 520.0);
        final fullArtTop =
            topPad + 72 + ((availableMiddle - artSize) / 2).clamp(0.0, 80.0);
        final fullArtRect = Rect.fromLTWH(
          (screenSize.width - artSize) / 2,
          fullArtTop,
          artSize,
          artSize,
        );
        final currentArtRect = Rect.lerp(miniArtRect, fullArtRect, t)!;

        final miniOpacity = (1.0 - t * 3.2).clamp(0.0, 1.0);
        final fullOpacity = ((t - 0.25) / 0.75).clamp(0.0, 1.0);
        final borderRadius = lerpDouble(8.0, 0.0, t)!;
        final artRadius = lerpDouble(4.0, 10.0, t)!;

        final isLiked = FavoritesService.instance.isFavorite(video.id);
        final durationMs = player.duration.inMilliseconds;
        final currentMs = _dragMs ?? player.position.inMilliseconds.toDouble();
        final sliderMax = durationMs > 0 ? durationMs.toDouble() : 1.0;
        final sliderValue = currentMs.clamp(0.0, sliderMax);
        final displayPosition = Duration(milliseconds: sliderValue.round());
        final isUnavailable =
            player.errorCode != null &&
            const [101, 150, 152].contains(player.errorCode);

        return Positioned.fromRect(
          rect: currentRect,
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && ExpandablePlayerController.instance.isExpanded) {
                ExpandablePlayerController.instance.close();
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (details) {
                ExpandablePlayerController.instance.updateDrag(
                  details.primaryDelta ?? 0,
                  screenSize.height,
                );
              },
              onVerticalDragEnd: (details) {
                ExpandablePlayerController.instance.endDrag(
                  details.primaryVelocity ?? 0,
                );
              },
              child: Material(
                color: Colors.transparent,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(borderRadius),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        const Color(0xff282828),
                        const Color(0xff161b1d),
                        t,
                      ),
                      gradient: t > 0.05
                          ? LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color.lerp(
                                  const Color(0xff282828),
                                  const Color(0xff2d4046),
                                  t,
                                )!,
                                Color.lerp(
                                  const Color(0xff282828),
                                  const Color(0xff161b1d),
                                  t,
                                )!,
                                Color.lerp(
                                  const Color(0xff282828),
                                  spotifyBlack,
                                  t,
                                )!,
                              ],
                              stops: const [0.0, 0.45, 1.0],
                            )
                          : null,
                    ),
                    child: Stack(
                      children: [
                        // Full-screen player UI (fades in as t -> 1.0)
                        if (fullOpacity > 0.01)
                          Positioned.fill(
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              minWidth: screenSize.width,
                              maxWidth: screenSize.width,
                              minHeight: screenSize.height,
                              maxHeight: screenSize.height,
                              child: Opacity(
                                opacity: fullOpacity,
                                child: IgnorePointer(
                                  ignoring: t < 0.85,
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      22,
                                      topPad + 6,
                                      22,
                                      bottomPad + 18,
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            IconButton(
                                              onPressed: () =>
                                                  ExpandablePlayerController
                                                      .instance
                                                      .close(),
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
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    player.queueTitle,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    player.usesWebView
                                                        ? 'Desktop WebView · Background audio'
                                                        : 'Background audio enabled',
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      color: spotifyGreen,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: () =>
                                                  _showMore(video, isLiked),
                                              icon: const Icon(
                                                Icons.more_horiz,
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(
                                          height:
                                              (fullArtTop - (topPad + 66))
                                                  .clamp(12.0, 120.0) +
                                              artSize,
                                        ),
                                        const Spacer(),
                                        if (isUnavailable) ...[
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: spotifySurface,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.info_outline,
                                                  size: 18,
                                                  color: spotifyGreen,
                                                ),
                                                const SizedBox(width: 8),
                                                const Expanded(
                                                  child: Text(
                                                    'Embed disabled by owner — open on YouTube',
                                                    style: TextStyle(
                                                      fontSize: 12,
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
                                                    mode: LaunchMode
                                                        .externalApplication,
                                                  ),
                                                  child: const Text(
                                                    'Open',
                                                    style: TextStyle(
                                                      color: spotifyGreen,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                        ],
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
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 22,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: -.3,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    video.artist,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: spotifyMuted,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: () => FavoritesService
                                                  .instance
                                                  .toggle(video),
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
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 20,
                                                      ),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          2,
                                                        ),
                                                    child: const LinearProgressIndicator(
                                                      minHeight: 3,
                                                      backgroundColor:
                                                          Colors.white24,
                                                      valueColor:
                                                          AlwaysStoppedAnimation<
                                                            Color
                                                          >(spotifyGreen),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            SliderTheme(
                                              data: SliderTheme.of(context).copyWith(
                                                trackHeight: 3,
                                                thumbShape:
                                                    const RoundSliderThumbShape(
                                                      enabledThumbRadius: 6,
                                                    ),
                                                overlayShape:
                                                    const RoundSliderOverlayShape(
                                                      overlayRadius: 14,
                                                    ),
                                                activeTrackColor: Colors.white,
                                                inactiveTrackColor:
                                                    Colors.white24,
                                                thumbColor: Colors.white,
                                              ),
                                              child: Slider(
                                                value: durationMs > 0
                                                    ? sliderValue
                                                    : 0,
                                                max: sliderMax,
                                                onChangeStart: durationMs > 0
                                                    ? (value) => setState(
                                                        () => _dragMs = value,
                                                      )
                                                    : null,
                                                onChanged: durationMs > 0
                                                    ? (value) => setState(
                                                        () => _dragMs = value,
                                                      )
                                                    : null,
                                                onChangeEnd: durationMs > 0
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
                                            ),
                                          ],
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                _formatDuration(
                                                  displayPosition,
                                                ),
                                                style: const TextStyle(
                                                  color: spotifyMuted,
                                                  fontSize: 11,
                                                ),
                                              ),
                                              Text(
                                                _formatDuration(
                                                  player.duration,
                                                ),
                                                style: const TextStyle(
                                                  color: spotifyMuted,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            IconButton(
                                              onPressed: player.toggleShuffle,
                                              icon: Icon(
                                                Icons.shuffle,
                                                color: player.isShuffle
                                                    ? spotifyGreen
                                                    : spotifyMuted,
                                                size: 24,
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: player.canPrevious
                                                  ? player.previous
                                                  : null,
                                              icon: Icon(
                                                Icons.skip_previous,
                                                size: 38,
                                                color: player.canPrevious
                                                    ? Colors.white
                                                    : Colors.white24,
                                              ),
                                            ),
                                            PulseEffect(
                                              active: player.isLoading,
                                              minOpacity: 0.55,
                                              child: GestureDetector(
                                                onTap: player.togglePlayPause,
                                                child: Container(
                                                  width: 68,
                                                  height: 68,
                                                  decoration:
                                                      const BoxDecoration(
                                                        color: Colors.white,
                                                        shape: BoxShape.circle,
                                                      ),
                                                  child: Icon(
                                                    player.isPlaying
                                                        ? Icons.pause
                                                        : Icons.play_arrow,
                                                    color: Colors.black,
                                                    size: 38,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: player.canNext
                                                  ? player.next
                                                  : null,
                                              icon: Icon(
                                                Icons.skip_next,
                                                size: 38,
                                                color: player.canNext
                                                    ? Colors.white
                                                    : Colors.white24,
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: player.toggleRepeat,
                                              icon: Icon(
                                                Icons.repeat,
                                                color: player.isRepeat
                                                    ? spotifyGreen
                                                    : spotifyMuted,
                                                size: 24,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 18),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            IconButton(
                                              onPressed: () {},
                                              icon: const Icon(
                                                Icons.speaker_group_outlined,
                                                color: spotifyMuted,
                                                size: 20,
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: player.hasQueue
                                                  ? () => _showQueue(player)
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
                                ),
                              ),
                            ),
                          ),

                        // Mini-player text/buttons (fade out as t -> 0.3)
                        if (miniOpacity > 0.01)
                          Positioned(
                            left: 58,
                            right: 8,
                            top: 0,
                            height: 54,
                            child: Opacity(
                              opacity: miniOpacity,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          video.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          video.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: spotifyMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    isLiked
                                        ? Icons.check_circle
                                        : Icons.add_circle_outline,
                                    color: isLiked
                                        ? spotifyGreen
                                        : Colors.white70,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 12),
                                  Icon(
                                    player.isPlaying
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    size: 28,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                              ),
                            ),
                          ),

                        // Morphing artwork (glides smoothly from mini-player left to full-player center)
                        Positioned(
                          left: currentArtRect.left - currentRect.left,
                          top: currentArtRect.top - currentRect.top,
                          width: currentArtRect.width,
                          height: currentArtRect.height,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(artRadius),
                              boxShadow: t > 0.2
                                  ? [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.54 * t,
                                        ),
                                        blurRadius: 28 * t,
                                        offset: Offset(0, 14 * t),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(artRadius),
                              child: ProgressiveArtwork(
                                url: video.resolvedArtworkUrl,
                                fallbackIconSize: lerpDouble(20, 72, t)!,
                                fallbackColor: spotifySurface,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showQueue(PlayerService player) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff242424),
      showDragHandle: true,
      builder: (context) => AnimatedBuilder(
        animation: player,
        builder: (context, _) => SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  'Playing from ${player.queueTitle}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: player.queue.length,
                  itemBuilder: (context, index) {
                    final item = player.queue[index];
                    final isCurrent = index == player.currentIndex;
                    final isManualQueue =
                        index > player.currentIndex &&
                        index <= player.currentIndex + player.manualQueueCount;
                    return ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: ProgressiveArtwork(
                          url: item.resolvedArtworkUrl,
                          width: 44,
                          height: 44,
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
                      trailing: isCurrent
                          ? Icon(
                              player.isPlaying ? Icons.graphic_eq : Icons.pause,
                              color: spotifyGreen,
                              size: 18,
                            )
                          : IconButton(
                              onPressed: () => player.removeFromQueue(index),
                              icon: const Icon(
                                Icons.close,
                                color: spotifyMuted,
                                size: 18,
                              ),
                              tooltip: 'Remove from queue',
                            ),
                      onTap: () {
                        Navigator.pop(context);
                        player.playFromQueueIndex(index);
                      },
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

  void _showMore(Video video, bool isLiked) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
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
                Navigator.pop(sheetContext);
              },
            ),
            ListTile(
              leading: const Icon(Icons.queue_music),
              title: const Text('Add to queue'),
              onTap: () {
                PlayerService.instance.addToQueue(video);
                Navigator.pop(sheetContext);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text('Added "${video.title}" to queue')),
                  );
              },
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new),
              title: const Text('Watch on YouTube'),
              onTap: () {
                Navigator.pop(sheetContext);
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
}
