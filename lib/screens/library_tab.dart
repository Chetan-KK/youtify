import 'package:flutter/material.dart';

import '../models/media_models.dart';
import '../services/availability_service.dart';
import '../services/favorites_service.dart';
import '../services/liked_playlists_service.dart';
import '../services/user_playlists_service.dart';
import '../widgets/media_tiles.dart';
import '../widgets/playlist_sheets.dart';
import '../widgets/spotify_ui.dart';

class LibraryTab extends StatefulWidget {
  const LibraryTab({
    super.key,
    required this.videos,
    required this.albums,
    required this.liked,
    required this.onPlay,
    required this.onMore,
    required this.onAlbum,
    required this.onCollection,
    required this.onSettings,
    required this.onProfile,
  });

  final List<Video> videos;
  final List<MusicAlbum> albums;
  final Set<String> liked;
  final ValueChanged<Video> onPlay;
  final ValueChanged<Video> onMore;
  final ValueChanged<MusicAlbum> onAlbum;
  final void Function(String, {List<Video>? items, UserPlaylist? userPlaylist})
  onCollection;
  final VoidCallback onSettings;
  final VoidCallback onProfile;

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  bool grid = false;
  final _searchController = TextEditingController();
  var _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      FavoritesService.instance,
      LikedPlaylistsService.instance,
      UserPlaylistsService.instance,
      AvailabilityService.instance,
    ]),
    builder: (context, _) {
      final favoriteItems = FavoritesService.instance.items;
      final allUserPlaylists = UserPlaylistsService.instance.items;
      final allLikedPlaylists = LikedPlaylistsService.instance.items;
      final q = _searchQuery.toLowerCase();
      final showLiked = q.isEmpty || 'liked songs'.contains(q);
      final userPlaylists = q.isEmpty
          ? allUserPlaylists
          : allUserPlaylists
                .where((p) => p.name.toLowerCase().contains(q))
                .toList();
      final likedPlaylists = q.isEmpty
          ? allLikedPlaylists
          : allLikedPlaylists
                .where(
                  (a) =>
                      a.title.toLowerCase().contains(q) ||
                      a.artist.toLowerCase().contains(q),
                )
                .toList();
      final likedOffset = showLiked ? 1 : 0;
      final loadingLibrary =
          UserPlaylistsService.instance.isLoading ||
          LikedPlaylistsService.instance.isLoading;
      final totalLibraryItems =
          likedOffset + userPlaylists.length + likedPlaylists.length;
      if (allLikedPlaylists.isNotEmpty) {
        AvailabilityService.instance.checkPlaylists(
          allLikedPlaylists.map((a) => a.playlistId),
        );
      }
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
              child: SizedBox(
                height: 34,
                child: Row(
                  children: [
                    UserAvatar(onTap: widget.onProfile),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Your Library',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => showCreatePlaylistSheet(context),
                      tooltip: 'Create playlist',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      icon: const Icon(Icons.add),
                    ),
                    IconButton(
                      onPressed: () => setState(() => grid = !grid),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      icon: Icon(grid ? Icons.view_list : Icons.grid_view),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  color: spotifySurface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  textAlignVertical: TextAlignVertical.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search in Your Library',
                    hintStyle: const TextStyle(
                      color: spotifyMuted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: spotifyMuted,
                      size: 20,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(
                              Icons.close,
                              color: spotifyMuted,
                              size: 18,
                            ),
                          )
                        : null,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Row(
                children: [
                  const Icon(Icons.swap_vert, size: 18),
                  const SizedBox(width: 8),
                  const Text(
                    'Liked Songs & Playlists',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    '$totalLibraryItems items',
                    style: const TextStyle(color: spotifyMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          if (grid)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 5, 16, 240),
              sliver: SliverGrid.builder(
                itemCount: loadingLibrary ? 4 : totalLibraryItems,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: .72,
                ),
                itemBuilder: (context, i) {
                  if (showLiked && i == 0) {
                    return LikedSongsCard(
                      count: favoriteItems.length,
                      onTap: () => widget.onCollection('Liked Songs'),
                    );
                  }
                  if (loadingLibrary) {
                    return const CardSkeleton();
                  }
                  final plIndex = i - likedOffset;
                  if (plIndex < userPlaylists.length) {
                    final pl = userPlaylists[plIndex];
                    return CoverCard(
                      video: Video(
                        id: pl.coverVideoId ?? '',
                        title: pl.name,
                        artist:
                            '${pl.isPublic ? 'Public' : 'Private'} playlist',
                      ),
                      subtitle:
                          '${pl.isPublic ? 'Public' : 'Private'} · ${pl.tracks.length} songs',
                      imageUrl: pl.coverUrl,
                      showLike: false,
                      badge: const UserAvatar(radius: 10),
                      onLongPress: () => showPlaylistSettingsSheet(context, pl),
                      onTap: () => widget.onCollection(
                        pl.name,
                        items: pl.tracks,
                        userPlaylist: pl,
                      ),
                    );
                  }
                  final album = likedPlaylists[plIndex - userPlaylists.length];
                  final unavailable = AvailabilityService.instance
                      .isPlaylistUnavailable(album.playlistId);
                  return CoverCard(
                    video: Video(
                      id: album.coverVideoId,
                      title: album.title,
                      artist: album.artist,
                    ),
                    subtitle: unavailable
                        ? 'Unavailable on YouTube'
                        : 'Playlist · ${album.artist}',
                    imageUrl: album.coverUrl,
                    showLike: false,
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
                      widget.onAlbum(album);
                    },
                  );
                },
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 240),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    if (showLiked && i == 0) {
                      return LibraryRow(
                        title: 'Liked Songs',
                        subtitle: '${favoriteItems.length} liked songs',
                        icon: Icons.favorite,
                        color: const Color(0xff5364d6),
                        onTap: () => widget.onCollection('Liked Songs'),
                      );
                    }
                    if (loadingLibrary) {
                      return const TrackSkeletonRow();
                    }
                    if (userPlaylists.isEmpty && likedPlaylists.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          q.isEmpty
                              ? 'Tap + to create a playlist, or heart any playlist to save it here.'
                              : 'No matching playlists found.',
                          style: const TextStyle(color: spotifyMuted),
                        ),
                      );
                    }
                    final plIndex = i - likedOffset;
                    if (plIndex < userPlaylists.length) {
                      final pl = userPlaylists[plIndex];
                      return LibraryRow(
                        title: pl.name,
                        subtitle:
                            '${pl.isPublic ? 'Public' : 'Private'} · ${pl.tracks.length} songs',
                        video: pl.coverVideoId != null
                            ? Video(
                                id: pl.coverVideoId!,
                                title: pl.name,
                                artist: '',
                              )
                            : null,
                        icon: Icons.queue_music,
                        color: const Color(0xff2d2d2d),
                        badge: const UserAvatar(radius: 8),
                        onLongPress: () =>
                            showPlaylistSettingsSheet(context, pl),
                        onTap: () => widget.onCollection(
                          pl.name,
                          items: pl.tracks,
                          userPlaylist: pl,
                        ),
                      );
                    }
                    final album =
                        likedPlaylists[plIndex - userPlaylists.length];
                    final unavailable = AvailabilityService.instance
                        .isPlaylistUnavailable(album.playlistId);
                    return LibraryRow(
                      title: album.title,
                      subtitle: unavailable
                          ? 'Unavailable on YouTube'
                          : 'Playlist · ${album.artist}',
                      video: Video(
                        id: album.coverVideoId,
                        title: album.title,
                        artist: album.artist,
                      ),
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
                        widget.onAlbum(album);
                      },
                    );
                  },
                  childCount: loadingLibrary
                      ? 4
                      : (userPlaylists.isEmpty && likedPlaylists.isEmpty
                            ? likedOffset + 1
                            : totalLibraryItems),
                ),
              ),
            ),
        ],
      );
    },
  );
}
