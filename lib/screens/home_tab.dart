import 'package:flutter/material.dart';

import '../data/demo_catalog.dart';
import '../models/media_models.dart';
import '../services/availability_service.dart';
import '../services/friends_service.dart';
import '../services/liked_playlists_service.dart';
import '../services/update_service.dart';
import '../services/user_playlists_service.dart';
import '../widgets/media_tiles.dart';
import '../widgets/spotify_ui.dart';
import '../widgets/update_dialog.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.videos,
    required this.recentVideos,
    required this.albums,
    required this.loadingCatalog,
    required this.onPlay,
    required this.onMore,
    required this.onAlbum,
    required this.onCollection,
    required this.onSeeAllLibrary,
    required this.onSettings,
    required this.onProfile,
    required this.onFriends,
  });

  final List<Video> videos;
  final List<Video> recentVideos;
  final List<MusicAlbum> albums;
  final bool loadingCatalog;
  final void Function(Video video, {List<Video>? queue, String? queueTitle})
  onPlay;
  final ValueChanged<Video> onMore;
  final ValueChanged<MusicAlbum> onAlbum;
  final void Function(String, {List<Video>? items, UserPlaylist? userPlaylist})
  onCollection;
  final VoidCallback onSeeAllLibrary;
  final VoidCallback onSettings;
  final VoidCallback onProfile;
  final VoidCallback onFriends;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverToBoxAdapter(
        child: _HomeTopBar(onProfile: onProfile, onFriends: onFriends),
      ),
      AnimatedBuilder(
        animation: LikedPlaylistsService.instance,
        builder: (context, _) {
          final likedPlaylists = LikedPlaylistsService.instance.items;
          final quickAlbums = <MusicAlbum>[];
          final seenIds = <String>{};
          for (final p in likedPlaylists) {
            if (seenIds.add(p.playlistId)) quickAlbums.add(p);
          }
          for (final p in quickMixAlbums) {
            if (quickAlbums.length >= 7) break;
            if (seenIds.add(p.playlistId)) quickAlbums.add(p);
          }
          final showQuickSkeleton =
              LikedPlaylistsService.instance.isLoading &&
              likedPlaylists.isEmpty;
          final screenWidth = MediaQuery.sizeOf(context).width;
          final isDesktopWidth = screenWidth >= 900;
          return SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            sliver: SliverGrid.builder(
              itemCount: showQuickSkeleton ? 8 : 1 + quickAlbums.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: isDesktopWidth
                    ? 4
                    : (screenWidth > 650 ? 3 : 2),
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 3.1,
                mainAxisExtent: isDesktopWidth ? 56 : null,
              ),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return LikedQuickTile(
                    onTap: () => onCollection('Liked Songs'),
                  );
                }
                if (showQuickSkeleton) {
                  return const QuickTileSkeleton();
                }
                final album = quickAlbums[i - 1];
                final unavailable = AvailabilityService.instance
                    .isPlaylistUnavailable(album.playlistId);
                return QuickTile(
                  video: Video(
                    id: album.coverVideoId,
                    title: album.title,
                    artist: album.artist,
                  ),
                  imageUrl: album.coverUrl,
                  isUnavailable: unavailable,
                  onTap: () {
                    if (unavailable) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              'YouTube probably removed "${album.title}" or made it private.',
                            ),
                          ),
                        );
                      return;
                    }
                    onAlbum(album);
                  },
                );
              },
            ),
          );
        },
      ),
      SliverToBoxAdapter(
        child: SectionHeading(
          title: 'Your top mixes',
          onSeeAll: () => onCollection('Your top mixes'),
        ),
      ),
      SliverToBoxAdapter(
        child: loadingCatalog && topMixAlbums.isEmpty
            ? const ShelfSkeleton()
            : AlbumShelf(albums: topMixAlbums, onTap: onAlbum),
      ),
      SliverToBoxAdapter(
        child: SectionHeading(
          title: 'Albums & playlists',
          onSeeAll: () => onCollection('Albums & playlists'),
        ),
      ),
      SliverToBoxAdapter(
        child: loadingCatalog && albums.isEmpty
            ? const ShelfSkeleton()
            : AlbumShelf(albums: albums, onTap: onAlbum),
      ),
      SliverToBoxAdapter(
        child: SectionHeading(
          title: 'Recently played',
          onSeeAll: () => onCollection(
            'Recently played',
            items: recentVideos.isNotEmpty
                ? recentVideos
                : videos.reversed.toList(),
          ),
        ),
      ),
      if (loadingCatalog && videos.isEmpty && recentVideos.isEmpty)
        SliverList.builder(
          itemCount: 4,
          itemBuilder: (_, _) => const TrackSkeletonRow(),
        )
      else ...[
        Builder(
          builder: (context) {
            final recentList =
                (recentVideos.isNotEmpty
                        ? recentVideos
                        : videos.reversed.toList())
                    .take(5)
                    .toList();
            return SliverList.builder(
              itemCount: recentList.length,
              itemBuilder: (context, i) {
                final video = recentList[i];
                return TrackRow(
                  index: i,
                  video: video,
                  onTap: () => onPlay(
                    video,
                    queue: recentList,
                    queueTitle: 'Recently played',
                  ),
                  onMore: () => onMore(video),
                );
              },
            );
          },
        ),
      ],
      SliverToBoxAdapter(
        child: SectionHeading(
          title: 'Trending tracks',
          onSeeAll: () => onCollection('Trending tracks', items: videos),
        ),
      ),
      if (loadingCatalog && videos.isEmpty)
        SliverList.builder(
          itemCount: 6,
          itemBuilder: (_, _) => const TrackSkeletonRow(),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 240),
          sliver: SliverList.builder(
            itemCount: videos.length,
            itemBuilder: (context, i) {
              final video = videos[i];
              return TrackRow(
                index: i,
                video: video,
                onTap: () =>
                    onPlay(video, queue: videos, queueTitle: 'Trending tracks'),
                onMore: () => onMore(video),
              );
            },
          ),
        ),
    ],
  );
}

class _HomeTopBar extends StatefulWidget {
  const _HomeTopBar({required this.onProfile, required this.onFriends});
  final VoidCallback onProfile;
  final VoidCallback onFriends;

  @override
  State<_HomeTopBar> createState() => _HomeTopBarState();
}

class _HomeTopBarState extends State<_HomeTopBar> {
  String selected = 'All';

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
    child: Row(
      children: [
        UserAvatar(onTap: widget.onProfile),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: ['All', 'Music', 'Videos']
                  .map(
                    (label) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _FilterChip(
                        label: label,
                        selected: selected == label,
                        onTap: () => setState(() => selected = label),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        AnimatedBuilder(
          animation: UpdateService.instance,
          builder: (context, _) {
            final update = UpdateService.instance.availableUpdate;
            if (update == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                message: 'Update available',
                child: InkWell(
                  onTap: () => showAppUpdateDialog(context, update),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0x221ed760),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.download_rounded,
                      size: 18,
                      color: spotifyGreen,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        AnimatedBuilder(
          animation: FriendsService.instance,
          builder: (context, _) {
            final hasIncoming =
                FriendsService.instance.incomingRequests.isNotEmpty;
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                message: 'Friends',
                child: InkWell(
                  onTap: widget.onFriends,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: spotifySurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(
                          Icons.people_outline_rounded,
                          size: 19,
                          color: Colors.white,
                        ),
                        if (hasIncoming)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: spotifyGreen,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    ),
  );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, this.selected = false, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        color: selected ? spotifyGreen : const Color(0xff282828),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: selected ? spotifyBlack : Colors.white,
        ),
      ),
    ),
  );
}
