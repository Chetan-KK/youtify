import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/media_models.dart';
import '../services/app_settings_service.dart';
import '../services/auth_service.dart';
import '../services/favorites_service.dart';
import '../services/player_service.dart';
import '../services/room_service.dart';
import 'progressive_artwork.dart';
import 'spotify_ui.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.avatarUrl,
    required this.initials,
    this.radius = 17,
    this.fontSize,
    this.backgroundColor = spotifyGreen,
    this.foregroundColor = spotifyBlack,
    this.fallbackIcon,
  });

  final String? avatarUrl;
  final String initials;
  final double radius;
  final double? fontSize;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: fallbackIcon != null
          ? Icon(
              fallbackIcon,
              size: radius * 1.12,
              color: Colors.white,
            )
          : Text(
              initials,
              style: TextStyle(
                color: foregroundColor,
                fontWeight: FontWeight.w800,
                fontSize: fontSize ?? radius * 0.76,
              ),
            ),
    );
    final url = avatarUrl?.trim();
    if (url != null && url.isNotEmpty) {
      final size = radius * 2;
      return ClipOval(
        child: Container(
          width: size,
          height: size,
          color: spotifySurface,
          child: Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => fallback,
          ),
        ),
      );
    }
    return fallback;
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.onTap,
    this.radius = 17,
    this.fontSize,
  });

  final VoidCallback? onTap;
  final double radius;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final avatar = AnimatedBuilder(
      animation: AuthService.instance,
      builder: (context, _) {
        final user = AuthService.instance.currentUser;
        return ProfileAvatar(
          avatarUrl: user?.avatarUrl,
          initials: user?.initials ?? 'U',
          radius: radius,
          fontSize: fontSize,
          backgroundColor:
              user != null ? spotifyGreen : const Color(0xff444444),
          foregroundColor: spotifyBlack,
          fallbackIcon: user == null ? Icons.person : null,
        );
      },
    );
    if (onTap == null) return avatar;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius + 3),
      child: avatar,
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    required this.onSeeAll,
  });

  final String title;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 24, 18, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -.4,
            ),
          ),
        ),
        TextButton(
          onPressed: onSeeAll,
          child: const Text(
            'See all',
            style: TextStyle(
              color: spotifyMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class AlbumShelf extends StatelessWidget {
  const AlbumShelf({super.key, required this.albums, required this.onTap});

  final List<MusicAlbum> albums;
  final ValueChanged<MusicAlbum> onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 229,
    child: ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      scrollDirection: Axis.horizontal,
      itemCount: albums.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (context, i) {
        final album = albums[i];
        return SizedBox(
          width: 150,
          child: CoverCard(
            video: Video(
              id: album.coverVideoId,
              title: album.title,
              artist: album.artist,
            ),
            subtitle: 'Album · ${album.artist}',
            imageUrl: album.coverUrl,
            showLike: false,
            onTap: () => onTap(album),
          ),
        );
      },
    ),
  );
}

class CoverCard extends StatelessWidget {
  const CoverCard({
    super.key,
    required this.video,
    required this.onTap,
    this.onLongPress,
    this.subtitle,
    this.imageUrl,
    this.showLike = true,
    this.isUnavailable = false,
    this.badge,
  });

  final Video video;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? subtitle;
  final String? imageUrl;
  final bool showLike;
  final bool isUnavailable;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: isUnavailable ? 0.45 : 1.0,
    child: InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(7),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: MediaThumbnail(
                          video: video,
                          imageUrl: imageUrl,
                        ),
                      ),
                      if (badge != null)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: badge!,
                        ),
                      if (showLike)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Color(0x99000000),
                              shape: BoxShape.circle,
                            ),
                            child: LikeButton(video: video, size: 18),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              video.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle ?? video.artist,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                height: 1.3,
                color: spotifyMuted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class SearchPlaylistCard extends StatelessWidget {
  const SearchPlaylistCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.coverVideoId,
    required this.isCommunity,
    required this.onTap,
    this.coverUrl,
  });

  final String title;
  final String subtitle;
  final String coverVideoId;
  final String? coverUrl;
  final bool isCommunity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final previewVideo = Video(
      id: coverVideoId,
      title: title,
      artist: subtitle,
      artworkUrl: coverUrl,
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xff181818),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: MediaThumbnail(
                      video: previewVideo,
                      imageUrl: coverUrl,
                    ),
                  ),
                  if (isCommunity)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Tooltip(
                        message: 'User public playlist',
                        triggerMode: TooltipTriggerMode.tap,
                        preferBelow: false,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            shape: BoxShape.circle,
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/logo.png',
                              width: 18,
                              height: 18,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                height: 1.3,
                color: spotifyMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class QuickTile extends StatelessWidget {
  const QuickTile({
    super.key,
    required this.video,
    required this.onTap,
    this.imageUrl,
    this.isUnavailable = false,
  });

  final Video video;
  final VoidCallback onTap;
  final String? imageUrl;
  final bool isUnavailable;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: isUnavailable ? 0.45 : 1.0,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Container(
          color: const Color(0xff2a2a2a),
          child: Row(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: MediaThumbnail(video: video, imageUrl: imageUrl),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    ),
  );
}

class LikedQuickTile extends StatelessWidget {
  const LikedQuickTile({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(5),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Container(
        color: const Color(0xff2a2a2a),
        child: Row(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xff450af5), Color(0xffc4efd9)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(
                  Icons.favorite,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'Liked Songs',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    ),
  );
}

class AlbumArt extends StatelessWidget {
  const AlbumArt({
    super.key,
    this.video,
    required this.size,
    this.radius = 6,
    this.imageUrl,
  });

  final Video? video;
  final double size;
  final double radius;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: video == null
        ? const ColoredBox(
            color: spotifySurface,
            child: Icon(Icons.music_note, size: 54),
          )
        : ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: MediaThumbnail(video: video!, imageUrl: imageUrl),
          ),
  );
}

class MediaThumbnail extends StatelessWidget {
  const MediaThumbnail({super.key, required this.video, this.imageUrl});

  final Video video;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) =>
      ProgressiveArtwork(url: imageUrl ?? video.resolvedArtworkUrl);
}

class LikedSongsCard extends StatelessWidget {
  const LikedSongsCard({super.key, required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(7),
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xff450af5), Color(0xffc4efd9)],
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Center(
                    child: Icon(Icons.favorite, color: Colors.white, size: 46),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Liked Songs',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Playlist · $count songs',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              height: 1.3,
              color: spotifyMuted,
            ),
          ),
        ],
      ),
    ),
  );
}

class LibraryRow extends StatelessWidget {
  const LibraryRow({
    super.key,
    required this.title,
    required this.subtitle,
    this.video,
    this.icon,
    this.color,
    this.onTap,
    this.onLongPress,
    this.isUnavailable = false,
    this.badge,
  });

  final String title;
  final String subtitle;
  final Video? video;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isUnavailable;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: isUnavailable ? 0.45 : 1.0,
    child: ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      contentPadding: const EdgeInsets.symmetric(vertical: 1),
      leading: video != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 52,
                height: 52,
                child: MediaThumbnail(video: video!),
              ),
            )
          : Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color ?? spotifySurface,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(icon ?? Icons.music_note, color: Colors.white),
            ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 6),
            badge!,
          ],
        ],
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 10, color: spotifyMuted),
      ),
      trailing: const Icon(
        Icons.chevron_right,
        color: spotifyMuted,
        size: 20,
      ),
    ),
  );
}

class TrackRow extends StatelessWidget {
  const TrackRow({
    super.key,
    required this.index,
    required this.video,
    required this.onTap,
    required this.onMore,
    this.showLike = true,
    this.isUnavailable = false,
  });

  final int index;
  final Video video;
  final VoidCallback onTap;
  final VoidCallback onMore;
  final bool showLike;
  final bool isUnavailable;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: PlayerService.instance,
    builder: (context, _) {
      final player = PlayerService.instance;
      final isCurrent = player.currentVideo?.id == video.id;
      final isPlaying = isCurrent && player.isPlaying;
      final row = ListTile(
        onTap: onTap,
        onLongPress: onMore,
        visualDensity: const VisualDensity(vertical: -2),
        minVerticalPadding: 4,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ProgressiveArtwork(
                  url: video.resolvedArtworkUrl,
                  width: 48,
                  height: 48,
                  loadHd: false,
                  fallbackIconSize: 20,
                ),
                if (isCurrent)
                  Container(
                    color: const Color(0x88000000),
                    alignment: Alignment.center,
                    child: PlayingBarsIcon(
                      playing: isPlaying,
                      color: spotifyGreen,
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
        ),
        title: Text(
          video.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
            color: isCurrent ? spotifyGreen : null,
          ),
        ),
        subtitle: Text(
          isUnavailable ? 'Unavailable on YouTube' : video.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: spotifyMuted, fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showLike) LikeButton(video: video, size: 20),
            IconButton(
              onPressed: onMore,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
              alignment: Alignment.centerRight,
              icon: const Icon(
                Icons.more_vert,
                size: 20,
                color: spotifyMuted,
              ),
            ),
          ],
        ),
      );

      if (isUnavailable) {
        return Opacity(opacity: 0.45, child: row);
      }

      return SwipeToQueueTile(
        onQueue: () async {
          final messenger = ScaffoldMessenger.of(context);
          if (RoomService.instance.canAddToQueue) {
            try {
              await RoomService.instance.addTrack(video);
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text('Added "${video.title}" to room queue'),
                    duration: const Duration(seconds: 2),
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
              SnackBar(
                content: Text('Added "${video.title}" to queue'),
                duration: const Duration(seconds: 2),
              ),
            );
        },
        child: row,
      );
    },
  );
}

class SwipeToQueueTile extends StatefulWidget {
  const SwipeToQueueTile({
    super.key,
    required this.onQueue,
    required this.child,
    this.onRemove,
  });

  final VoidCallback onQueue;
  final VoidCallback? onRemove;
  final Widget child;

  @override
  State<SwipeToQueueTile> createState() => _SwipeToQueueTileState();
}

class _SwipeToQueueTileState extends State<SwipeToQueueTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _resetController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  Animation<double>? _resetAnim;
  double _dragX = 0;
  bool _triggeredHaptic = false;

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  void _animateBack() {
    final start = _dragX;
    if (start == 0) return;
    _resetAnim =
        Tween<double>(begin: start, end: 0).animate(
          CurvedAnimation(parent: _resetController, curve: Curves.easeOutCubic),
        )..addListener(() {
          if (mounted) {
            setState(() => _dragX = _resetAnim!.value);
          }
        });
    _resetController
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final triggerThreshold = screenWidth * 0.45;
    final maxDrag = screenWidth * 0.55;

    return AnimatedBuilder(
      animation: AppSettingsService.instance,
      builder: (context, _) {
        final dir = AppSettingsService.instance.swipeDirection;
        final hasRemove = widget.onRemove != null;
        final queueOnRight = dir != SwipeQueueDirection.left;
        final allowRight =
            hasRemove ||
            dir == SwipeQueueDirection.right ||
            dir == SwipeQueueDirection.both;
        final allowLeft =
            hasRemove ||
            dir == SwipeQueueDirection.left ||
            dir == SwipeQueueDirection.both;
        final minDrag = allowLeft ? -maxDrag : 0.0;
        final maxAllowedDrag = allowRight ? maxDrag : 0.0;
        final reached = _dragX.abs() >= triggerThreshold;
        final swipingRight = _dragX > 0;
        final isRemoveAction =
            hasRemove && (queueOnRight ? !swipingRight : swipingRight);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            _resetController.stop();
            _triggeredHaptic = false;
          },
          onHorizontalDragUpdate: (details) {
            final next = (_dragX + details.delta.dx).clamp(
              minDrag,
              maxAllowedDrag,
            );
            if (next.abs() >= triggerThreshold && !_triggeredHaptic) {
              _triggeredHaptic = true;
              HapticFeedback.lightImpact();
            } else if (next.abs() < triggerThreshold) {
              _triggeredHaptic = false;
            }
            if (next != _dragX) {
              setState(() => _dragX = next);
            }
          },
          onHorizontalDragEnd: (_) {
            if (_dragX.abs() >= triggerThreshold) {
              if (isRemoveAction) {
                widget.onRemove?.call();
              } else {
                widget.onQueue();
              }
            }
            _animateBack();
          },
          onHorizontalDragCancel: _animateBack,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_dragX != 0)
                Positioned.fill(
                  child: Container(
                    color: isRemoveAction
                        ? (reached
                              ? Colors.redAccent
                              : const Color(0xff9e2a2a))
                        : (reached ? spotifyGreen : const Color(0xff188c44)),
                    alignment: swipingRight
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: swipingRight
                          ? [
                              Icon(
                                isRemoveAction
                                    ? Icons.delete_outline
                                    : (reached
                                          ? Icons.playlist_add_check
                                          : Icons.queue_music),
                                color: isRemoveAction
                                    ? Colors.white
                                    : spotifyBlack,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isRemoveAction
                                    ? (reached ? 'Release to remove' : 'Remove')
                                    : (reached
                                          ? 'Release to queue'
                                          : 'Add to queue'),
                                style: TextStyle(
                                  color: isRemoveAction
                                      ? Colors.white
                                      : spotifyBlack,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ]
                          : [
                              Text(
                                isRemoveAction
                                    ? (reached ? 'Release to remove' : 'Remove')
                                    : (reached
                                          ? 'Release to queue'
                                          : 'Add to queue'),
                                style: TextStyle(
                                  color: isRemoveAction
                                      ? Colors.white
                                      : spotifyBlack,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                isRemoveAction
                                    ? Icons.delete_outline
                                    : (reached
                                          ? Icons.playlist_add_check
                                          : Icons.queue_music),
                                color: isRemoveAction
                                    ? Colors.white
                                    : spotifyBlack,
                              ),
                            ],
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(_dragX, 0),
                child: _dragX != 0
                    ? ColoredBox(color: spotifyBlack, child: widget.child)
                    : widget.child,
              ),
            ],
          ),
        );
      },
    );
  }
}

class LikeButton extends StatelessWidget {
  const LikeButton({super.key, required this.video, this.size = 22});

  final Video video;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: FavoritesService.instance,
    builder: (context, _) {
      final isLiked = FavoritesService.instance.isFavorite(video.id);
      return IconButton(
        onPressed: () => FavoritesService.instance.toggle(video),
        visualDensity: VisualDensity.compact,
        icon: Icon(
          isLiked ? Icons.favorite : Icons.favorite_border,
          color: isLiked ? spotifyGreen : spotifyMuted,
          size: size,
        ),
      );
    },
  );
}

class TrackSkeletonRow extends StatelessWidget {
  const TrackSkeletonRow({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      children: [
        SkeletonBox(width: 18, height: 12),
        SizedBox(width: 12),
        SkeletonBox(width: 48, height: 48, radius: 4),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 170, height: 13),
              SizedBox(height: 8),
              SkeletonBox(width: 110, height: 10),
            ],
          ),
        ),
        SizedBox(width: 12),
        SkeletonBox(width: 16, height: 16, radius: 8),
      ],
    ),
  );
}

class CardSkeleton extends StatelessWidget {
  const CardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: SkeletonBox(height: double.infinity, radius: 6),
            ),
          ),
        ),
        SizedBox(height: 8),
        SkeletonBox(width: 110, height: 12),
        SizedBox(height: 6),
        SkeletonBox(width: 75, height: 10),
      ],
    ),
  );
}

class QuickTileSkeleton extends StatelessWidget {
  const QuickTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(5),
    child: Container(
      color: const Color(0xff282828),
      child: const Row(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: SkeletonBox(height: double.infinity, radius: 0),
          ),
          SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: 12),
              child: SkeletonBox(height: 11),
            ),
          ),
        ],
      ),
    ),
  );
}

class ShelfSkeleton extends StatelessWidget {
  const ShelfSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 229,
    child: ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      scrollDirection: Axis.horizontal,
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, _) => const SizedBox(width: 150, child: CardSkeleton()),
    ),
  );
}
