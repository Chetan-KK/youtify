import 'package:flutter/material.dart';

import '../models/media_models.dart';
import '../screens/player_screen.dart';
import '../screens/room_screen.dart';
import '../services/artwork_color_service.dart';
import '../services/auth_service.dart';
import '../services/favorites_service.dart';
import '../services/player_service.dart';
import '../services/room_service.dart';
import '../services/user_playlists_service.dart';
import 'media_tiles.dart';
import 'progressive_artwork.dart';
import 'spotify_ui.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: PlayerService.instance,
    builder: (context, _) {
      final player = PlayerService.instance;
      final video = player.currentVideo;
      if (video == null) return const SizedBox.shrink();

      final cachedColor =
          ArtworkColorService.instance.cached(video.resolvedArtworkUrl) ??
          const Color(0xff282828);
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 2),
        child: InkWell(
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.of(context).push(PlayerScreen.route());
          },
          borderRadius: BorderRadius.circular(8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: FutureBuilder<Color>(
              key: ValueKey(video.resolvedArtworkUrl),
              future: ArtworkColorService.instance.getDominantColor(
                video.resolvedArtworkUrl,
                fallback: const Color(0xff282828),
              ),
              initialData: cachedColor,
              builder: (context, snapshot) {
                final bgColor = snapshot.data ?? cachedColor;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  color: bgColor,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 56,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            children: [
                              PulseEffect(
                                active: player.isLoading,
                                minOpacity: 0.5,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: ProgressiveArtwork(
                                    url: video.resolvedArtworkUrl,
                                    width: 42,
                                    height: 42,
                                    loadHd: false,
                                    fallbackIconSize: 20,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      video.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      video.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xffd0d0d0),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              AnimatedBuilder(
                                animation: FavoritesService.instance,
                                builder: (context, _) {
                                  final isLiked = FavoritesService.instance
                                      .isFavorite(video.id);
                                  return IconButton(
                                    onPressed: () =>
                                        FavoritesService.instance.toggle(video),
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      isLiked
                                          ? Icons.check_circle
                                          : Icons.add_circle_outline,
                                      color: isLiked
                                          ? spotifyGreen
                                          : Colors.white70,
                                      size: 24,
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                onPressed: player.togglePlayPause,
                                icon: Icon(
                                  player.isPlaying
                                      ? Icons.pause
                                      : Icons.play_arrow,
                                  size: 28,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      LinearProgressIndicator(
                        value: player.isLoading ? null : player.progress,
                        minHeight: 2,
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          player.isLoading ? spotifyGreen : Colors.white,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class CollapsedRoomBar extends StatelessWidget {
  const CollapsedRoomBar({super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      RoomService.instance,
      PlayerService.instance,
    ]),
    builder: (context, _) {
      final room = RoomService.instance.room;
      if (room == null) return const SizedBox.shrink();
      final player = PlayerService.instance;
      final isLoading =
          player.currentVideo != null &&
          (player.isLoading || player.isBuffering);

      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
        child: Material(
          color: const Color(0xff354650),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: () => showRoomSheet(context),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  if (isLoading) ...[
                    const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: spotifyGreen,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      "${room.ownerName}'s Room",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  for (var i = 0; i < room.members.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: ProfileAvatar(
                        avatarUrl: room.members[i].avatarUrl ??
                            (room.members[i].id ==
                                    AuthService.instance.currentUser?.id
                                ? AuthService.instance.currentUser?.avatarUrl
                                : null),
                        initials: room.members[i].name.isNotEmpty
                            ? room.members[i].name[0].toUpperCase()
                            : '?',
                        radius: 12,
                        fontSize: 10,
                        backgroundColor: room.members[i].isOwner
                            ? spotifyGreen
                            : const Color(0xff222222),
                        foregroundColor: room.members[i].isOwner
                            ? spotifyBlack
                            : Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.selectedTab,
    required this.onSelectTab,
    required this.showNav,
  });

  final int selectedTab;
  final ValueChanged<int> onSelectTab;
  final bool showNav;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.58),
          Colors.black.withValues(alpha: 0.84),
          Colors.black.withValues(alpha: 0.96),
        ],
        stops: const [0.0, 0.28, 0.68, 1.0],
      ),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CollapsedRoomBar(),
        const MiniPlayer(),
        if (showNav)
          NavigationBarTheme(
            data: NavigationBarThemeData(
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final isSelected = states.contains(WidgetState.selected);
                return TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.white : spotifyMuted,
                );
              }),
            ),
            child: NavigationBar(
              height: 62,
              backgroundColor: Colors.transparent,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              indicatorColor: Colors.transparent,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: selectedTab,
              onDestinationSelected: onSelectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined, color: spotifyMuted),
                  selectedIcon: Icon(Icons.home_filled, color: Colors.white),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.search, color: spotifyMuted),
                  selectedIcon: Icon(Icons.search, color: Colors.white),
                  label: 'Search',
                ),
                NavigationDestination(
                  icon: Icon(
                    Icons.library_music_outlined,
                    color: spotifyMuted,
                  ),
                  selectedIcon: Icon(Icons.library_music, color: Colors.white),
                  label: 'Your Library',
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class SideNavigation extends StatelessWidget {
  const SideNavigation({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onProfile,
    required this.onSettings,
    required this.onCollection,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onProfile;
  final VoidCallback onSettings;
  final void Function(String, {List<Video>? items, UserPlaylist? userPlaylist})
  onCollection;

  @override
  Widget build(BuildContext context) => Container(
    width: 225,
    margin: const EdgeInsets.fromLTRB(8, 8, 8, 8),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.black,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/logo.png', width: 30, height: 30),
            ),
            const SizedBox(width: 8),
            const Text(
              'youtify',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 21),
            ),
          ],
        ),
        const SizedBox(height: 35),
        _sideItem(Icons.home_filled, 'Home', 0),
        _sideItem(Icons.search, 'Search', 1),
        const SizedBox(height: 14),
        _sideItem(Icons.library_music, 'Your Library', 2),
        const Divider(height: 34, color: Color(0xff333333)),
        _textItem('Liked Songs', () => onCollection('Liked Songs')),
        _textItem('Recently Played', () => onCollection('Recently played')),
        _textItem('Your playlists', () => onCollection('Your playlists')),
        const Spacer(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline),
          title: const Text('Profile', style: TextStyle(fontSize: 13)),
          onTap: onProfile,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Settings', style: TextStyle(fontSize: 13)),
          onTap: onSettings,
        ),
      ],
    ),
  );

  Widget _sideItem(IconData icon, String title, int index) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    leading: Icon(
      icon,
      color: selected == index ? Colors.white : spotifyMuted,
    ),
    title: Text(
      title,
      style: TextStyle(
        color: selected == index ? Colors.white : spotifyMuted,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
    onTap: () => onSelect(index),
  );

  Widget _textItem(String title, VoidCallback onTap) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    dense: true,
    title: Text(
      title,
      style: const TextStyle(fontSize: 12, color: spotifyMuted),
    ),
    onTap: onTap,
  );
}
