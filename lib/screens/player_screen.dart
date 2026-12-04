import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/media_models.dart';
import '../services/favorites_service.dart';
import '../services/player_service.dart';
import '../widgets/progressive_artwork.dart';
import '../widgets/spotify_ui.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  static Route<void> route() => PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, _, _) => const PlayerScreen(),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
      child: child,
    ),
  );

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  double? _dragMs;
  double _dismissDragOffset = 0;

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
      final durationMs = player.duration.inMilliseconds;
      final currentMs = _dragMs ?? player.position.inMilliseconds.toDouble();
      final sliderMax = durationMs > 0 ? durationMs.toDouble() : 1.0;
      final sliderValue = currentMs.clamp(0.0, sliderMax);
      final displayPosition = Duration(milliseconds: sliderValue.round());
      final isUnavailable =
          player.errorCode != null &&
          const [101, 150, 152].contains(player.errorCode);

      final dragOpacity = (1.0 - (_dismissDragOffset / 320)).clamp(0.0, 1.0);

      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragUpdate: (details) {
          if (details.delta.dy > 0 || _dismissDragOffset > 0) {
            setState(() {
              _dismissDragOffset = (_dismissDragOffset + details.delta.dy)
                  .clamp(0.0, 420.0);
            });
          }
        },
        onVerticalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (_dismissDragOffset > 110 || velocity > 650) {
            Navigator.of(context).pop();
          } else if (_dismissDragOffset > 0) {
            setState(() => _dismissDragOffset = 0);
          }
        },
        onVerticalDragCancel: () {
          if (_dismissDragOffset > 0) {
            setState(() => _dismissDragOffset = 0);
          }
        },
        child: Transform.translate(
          offset: Offset(0, _dismissDragOffset),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xff2d4046).withValues(alpha: dragOpacity),
                    const Color(0xff161b1d).withValues(alpha: dragOpacity),
                    spotifyBlack.withValues(alpha: dragOpacity),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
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
                                const SizedBox(height: 2),
                                Text(
                                  player.usesWebView
                                      ? 'Desktop WebView · Background audio'
                                      : 'Background audio enabled',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: spotifyGreen,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _showMore(context, video, isLiked),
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
                            child: Hero(
                              tag: 'player_artwork_${video.id}',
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
                                  Uri.https('www.youtube.com', '/watch', {
                                    'v': video.id,
                                  }),
                                  mode: LaunchMode.externalApplication,
                                ),
                                child: const Text('YouTube'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                              isLiked ? Icons.favorite : Icons.favorite_border,
                              color: isLiked ? spotifyGreen : Colors.white,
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: const LinearProgressIndicator(
                                    minHeight: 3,
                                    backgroundColor: Colors.white24,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      spotifyGreen,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                              activeTrackColor: Colors.white,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                            ),
                            child: Slider(
                              value: durationMs > 0 ? sliderValue : 0,
                              max: sliderMax,
                              onChangeStart: durationMs > 0
                                  ? (value) => setState(() => _dragMs = value)
                                  : null,
                              onChanged: durationMs > 0
                                  ? (value) => setState(() => _dragMs = value)
                                  : null,
                              onChangeEnd: durationMs > 0
                                  ? (value) {
                                      setState(() => _dragMs = null);
                                      player.seekTo(
                                        Duration(milliseconds: value.round()),
                                      );
                                    }
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: player.toggleShuffle,
                            icon: Icon(
                              Icons.shuffle,
                              color: player.isShuffle
                                  ? spotifyGreen
                                  : Colors.white,
                              size: 24,
                            ),
                          ),
                          IconButton(
                            onPressed: player.canPrevious
                                ? player.previous
                                : null,
                            iconSize: 40,
                            color: Colors.white,
                            disabledColor: Colors.white24,
                            icon: const Icon(Icons.skip_previous),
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
                          IconButton(
                            onPressed: player.canNext ? player.next : null,
                            iconSize: 40,
                            color: Colors.white,
                            disabledColor: Colors.white24,
                            icon: const Icon(Icons.skip_next),
                          ),
                          IconButton(
                            onPressed: player.toggleRepeat,
                            icon: Icon(
                              Icons.repeat,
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
              ),
            ),
          ),
        ),
      );
    },
  );

  void _showQueue(BuildContext context, PlayerService player) {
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
              leading: const Icon(Icons.queue_music),
              title: const Text('Add to queue'),
              onTap: () {
                PlayerService.instance.addToQueue(video);
                Navigator.pop(context);
                ScaffoldMessenger.of(this.context)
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
