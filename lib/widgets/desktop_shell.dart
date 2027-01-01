import 'package:flutter/material.dart';

import '../models/media_models.dart';
import '../screens/auth_screens.dart';
import '../screens/player_screen.dart';
import '../screens/room_screen.dart';
import '../services/artwork_color_service.dart';
import '../services/auth_service.dart';
import '../services/desktop_browser_player.dart';
import '../services/favorites_service.dart';
import '../services/liked_playlists_service.dart';
import '../services/player_service.dart';
import '../services/room_service.dart';
import '../services/update_service.dart';
import '../services/user_playlists_service.dart';
import 'media_tiles.dart';
import 'lyrics_view.dart';
import 'playlist_sheets.dart';
import 'progressive_artwork.dart';
import 'spotify_ui.dart';
import 'update_dialog.dart';

String _formatClock(Duration d) {
  final totalSeconds = d.inSeconds.clamp(0, 359999);
  final minutes = totalSeconds ~/ 60;
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

void _showDesktopDebugSheet(BuildContext context) {
  showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (dialogCtx) => const _DesktopBrowserDebugDialog(),
  );
}

class _DesktopBrowserDebugDialog extends StatefulWidget {
  const _DesktopBrowserDebugDialog();

  @override
  State<_DesktopBrowserDebugDialog> createState() =>
      _DesktopBrowserDebugDialogState();
}

class _DesktopBrowserDebugDialogState
    extends State<_DesktopBrowserDebugDialog> {
  DesktopBrowserSnapshot? _snapshot;
  bool _loading = true;
  bool _togglingWindow = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final snap = await DesktopBrowserPlayer.instance.captureDebugSnapshot();
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _loading = false;
    });
  }

  Future<void> _toggleVisible() async {
    setState(() => _togglingWindow = true);
    await DesktopBrowserPlayer.instance.toggleVisibleMode();
    await _refresh();
    if (mounted) setState(() => _togglingWindow = false);
  }

  @override
  Widget build(BuildContext context) {
    final player = PlayerService.instance;
    final browser = DesktopBrowserPlayer.instance;
    final snap = _snapshot;
    final logs = browser.logs;

    return Dialog(
      backgroundColor: const Color(0xff181818),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.public,
                    color: spotifyGreen,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Background Browser Debug',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _togglingWindow ? null : _toggleVisible,
                    icon: Icon(
                      browser.isVisibleMode
                          ? Icons.visibility_off_outlined
                          : Icons.open_in_new,
                      size: 16,
                    ),
                    label: Text(
                      _togglingWindow
                          ? 'Switching...'
                          : browser.isVisibleMode
                          ? 'Hide window'
                          : 'Show browser window',
                    ),
                  ),
                  IconButton(
                    onPressed: _loading ? null : _refresh,
                    tooltip: 'Refresh screenshot',
                    icon: const Icon(Icons.refresh, color: Colors.white70),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: spotifyMuted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'URL: ${snap?.url ?? '-'}\n'
                'Title: ${snap?.title ?? '-'}\n'
                'Player: playing=${player.isPlaying}, buffering=${player.isBuffering}, pos=${_formatClock(player.position)}/${_formatClock(player.duration)}\n'
                'JS: ${snap?.infoJson ?? snap?.error ?? ''}',
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: spotifyMuted,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _loading
                      ? const Center(child: SpotifyLoader(size: 28))
                      : snap?.pngBytes != null
                      ? Image.memory(snap!.pngBytes!, fit: BoxFit.contain)
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              snap?.error ??
                                  'No screenshot available yet. Play a song first.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: spotifyMuted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 90,
                width: double.infinity,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ListView.builder(
                    itemCount: logs.length,
                    itemBuilder: (_, i) => Text(
                      logs[i],
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DesktopShell extends StatefulWidget {
  const DesktopShell({
    super.key,
    required this.selectedTab,
    required this.canPopActiveNav,
    required this.onBack,
    required this.onSelectTab,
    required this.searchController,
    required this.onSearch,
    required this.onProfile,
    required this.onSettings,
    required this.onFriends,
    required this.onCollection,
    required this.onAlbum,
    required this.onMore,
    required this.liked,
    required this.albums,
    required this.recent,
    required this.centerChild,
  });

  final int selectedTab;
  final bool canPopActiveNav;
  final VoidCallback onBack;
  final ValueChanged<int> onSelectTab;
  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final VoidCallback onProfile;
  final VoidCallback onSettings;
  final VoidCallback onFriends;
  final void Function(
    String title, {
    List<Video>? items,
    UserPlaylist? userPlaylist,
    String? subtitle,
  })
  onCollection;
  final ValueChanged<MusicAlbum> onAlbum;
  final ValueChanged<Video> onMore;
  final List<Video> liked;
  final List<MusicAlbum> albums;
  final List<Video> recent;
  final Widget centerChild;

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  bool _showNowPlaying = true;
  bool _showLyrics = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          _DesktopTopBar(
            selectedTab: widget.selectedTab,
            canPopActiveNav: widget.canPopActiveNav || _showLyrics,
            onBack: () {
              if (_showLyrics) {
                setState(() => _showLyrics = false);
                return;
              }
              widget.onBack();
            },
            onSelectTab: (t) {
              if (_showLyrics) setState(() => _showLyrics = false);
              widget.onSelectTab(t);
            },
            searchController: widget.searchController,
            onSearch: (q) {
              if (_showLyrics) setState(() => _showLyrics = false);
              widget.onSearch(q);
            },
            onProfile: () {
              if (_showLyrics) setState(() => _showLyrics = false);
              widget.onProfile();
            },
            onSettings: () {
              if (_showLyrics) setState(() => _showLyrics = false);
              widget.onSettings();
            },
            onFriends: () {
              if (_showLyrics) setState(() => _showLyrics = false);
              widget.onFriends();
            },
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  _DesktopLibrarySidebar(
                    liked: widget.liked,
                    albums: widget.albums,
                    recent: widget.recent,
                    onCollection: (title, {items, userPlaylist, subtitle}) {
                      if (_showLyrics) setState(() => _showLyrics = false);
                      widget.onCollection(
                        title,
                        items: items,
                        userPlaylist: userPlaylist,
                        subtitle: subtitle,
                      );
                    },
                    onAlbum: (album) {
                      if (_showLyrics) setState(() => _showLyrics = false);
                      widget.onAlbum(album);
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        color: spotifyBlack,
                        child: AnimatedBuilder(
                          animation: PlayerService.instance,
                          builder: (context, _) {
                            final current = PlayerService.instance.currentVideo;
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                widget.centerChild,
                                if (_showLyrics && current != null)
                                  _DesktopCenterLyricsView(video: current),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: PlayerService.instance,
                    builder: (context, _) {
                      final hasVideo =
                          PlayerService.instance.currentVideo != null;
                      if (!hasVideo || !_showNowPlaying) {
                        return const SizedBox.shrink();
                      }
                      return Row(
                        children: [
                          const SizedBox(width: 8),
                          _DesktopNowPlayingPanel(
                            onClose: () =>
                                setState(() => _showNowPlaying = false),
                            onMore: widget.onMore,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          _DesktopPlayerBar(
            showNowPlaying: _showNowPlaying,
            showLyrics: _showLyrics,
            onToggleNowPlaying: () =>
                setState(() => _showNowPlaying = !_showNowPlaying),
            onToggleLyrics: () => setState(() => _showLyrics = !_showLyrics),
          ),
        ],
      ),
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.selectedTab,
    required this.canPopActiveNav,
    required this.onBack,
    required this.onSelectTab,
    required this.searchController,
    required this.onSearch,
    required this.onProfile,
    required this.onSettings,
    required this.onFriends,
  });

  final int selectedTab;
  final bool canPopActiveNav;
  final VoidCallback onBack;
  final ValueChanged<int> onSelectTab;
  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final VoidCallback onProfile;
  final VoidCallback onSettings;
  final VoidCallback onFriends;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      color: Colors.black,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          InkWell(
            onTap: () => onSelectTab(0),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Image.asset('assets/logo.png', width: 28, height: 28),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            onPressed: (canPopActiveNav || selectedTab != 0) ? onBack : null,
            tooltip: 'Back',
            icon: Icon(
              Icons.chevron_left_rounded,
              size: 28,
              color: (canPopActiveNav || selectedTab != 0)
                  ? Colors.white
                  : Colors.white24,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: () => onSelectTab(0),
            tooltip: 'Home',
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xff1f1f1f),
              fixedSize: const Size(42, 42),
            ),
            icon: Icon(
              selectedTab == 0 ? Icons.home_filled : Icons.home_outlined,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SizedBox(
              height: 42,
              child: TextField(
                controller: searchController,
                style: const TextStyle(fontSize: 14, color: Colors.white),
                onTap: () {
                  if (selectedTab != 1) onSelectTab(1);
                },
                onSubmitted: (val) {
                  if (selectedTab != 1) onSelectTab(1);
                  onSearch(val);
                },
                decoration: InputDecoration(
                  hintText: 'What do you want to play?',
                  hintStyle: const TextStyle(color: spotifyMuted, fontSize: 13.5),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: spotifyMuted,
                    size: 20,
                  ),
                  suffixIcon: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: searchController,
                    builder: (context, value, _) {
                      if (value.text.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return IconButton(
                        icon: const Icon(
                          Icons.close,
                          size: 18,
                          color: spotifyMuted,
                        ),
                        onPressed: () {
                          searchController.clear();
                          onSearch('');
                        },
                      );
                    },
                  ),
                  filled: true,
                  fillColor: const Color(0xff1f1f1f),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(
                      color: Colors.white38,
                      width: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          AnimatedBuilder(
            animation: Listenable.merge([
              UpdateService.instance,
              AuthService.instance,
            ]),
            builder: (context, _) {
              final update = UpdateService.instance.availableUpdate;
              final user = AuthService.instance.currentUser;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (update != null) ...[
                    Tooltip(
                      message: 'Update available: ${update.displayTag}',
                      child: IconButton(
                        onPressed: () => showAppUpdateDialog(context, update),
                        icon: const Icon(
                          Icons.download_for_offline_outlined,
                          color: spotifyGreen,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                  IconButton(
                    onPressed: () => _showDesktopDebugSheet(context),
                    tooltip: 'Playback Debug',
                    icon: const Icon(
                      Icons.bug_report_outlined,
                      color: Colors.white70,
                      size: 20,
                    ),
                  ),
                  IconButton(
                    onPressed: onFriends,
                    tooltip: 'Friends & Shared Rooms',
                    icon: const Icon(
                      Icons.people_outline_rounded,
                      color: Colors.white70,
                      size: 22,
                    ),
                  ),
                  IconButton(
                    onPressed: onSettings,
                    tooltip: 'Settings',
                    icon: const Icon(
                      Icons.settings_outlined,
                      color: Colors.white70,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: onProfile,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ProfileAvatar(
                        avatarUrl: user?.avatarUrl,
                        initials: user?.initials ?? 'Y',
                        radius: 15,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DesktopLibrarySidebar extends StatefulWidget {
  const _DesktopLibrarySidebar({
    required this.liked,
    required this.albums,
    required this.recent,
    required this.onCollection,
    required this.onAlbum,
  });

  final List<Video> liked;
  final List<MusicAlbum> albums;
  final List<Video> recent;
  final void Function(
    String title, {
    List<Video>? items,
    UserPlaylist? userPlaylist,
    String? subtitle,
  })
  onCollection;
  final ValueChanged<MusicAlbum> onAlbum;

  @override
  State<_DesktopLibrarySidebar> createState() => _DesktopLibrarySidebarState();
}

class _DesktopLibrarySidebarState extends State<_DesktopLibrarySidebar> {
  String _filter = 'All';

  Future<void> _createPlaylist() async {
    if (!AuthService.instance.isAuthenticated) {
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => const AccountAccessScreen()),
      );
      return;
    }
    final created = await showCreatePlaylistSheet(context);
    if (created != null && mounted) {
      widget.onCollection(
        created.name,
        items: created.tracks,
        userPlaylist: created,
        subtitle: created.isPublic ? 'Public playlist' : 'Private playlist',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 272,
      decoration: BoxDecoration(
        color: spotifyBlack,
        borderRadius: BorderRadius.circular(10),
      ),
      child: AnimatedBuilder(
        animation: Listenable.merge([
          UserPlaylistsService.instance,
          LikedPlaylistsService.instance,
          FavoritesService.instance,
          PlayerService.instance,
        ]),
        builder: (context, _) {
          final userPlaylists = UserPlaylistsService.instance.items;
          final likedPlaylists = LikedPlaylistsService.instance.items;
          final currentQueueTitle = PlayerService.instance.queueTitle;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.library_music_rounded,
                      color: spotifyMuted,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Your Library',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _createPlaylist,
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xff1f1f1f),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        minimumSize: Size.zero,
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text(
                        'Create',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final chip in const ['All', 'Playlists', 'Albums'])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(chip),
                          selected: _filter == chip,
                          onSelected: (_) => setState(() => _filter = chip),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _filter == chip
                                ? spotifyBlack
                                : Colors.white,
                          ),
                          selectedColor: Colors.white,
                          backgroundColor: const Color(0xff232323),
                          showCheckmark: false,
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 12),
                  children: [
                    if (_filter == 'All' || _filter == 'Playlists') ...[
                      _SidebarItem(
                        title: 'Liked Songs',
                        subtitle: 'Playlist • ${widget.liked.length} songs',
                        active: currentQueueTitle == 'Liked Songs',
                        leading: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xff4a29f5), Color(0xffc3e8de)],
                            ),
                          ),
                          child: const Icon(
                            Icons.favorite,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        onTap: () => widget.onCollection(
                          'Liked Songs',
                          items: widget.liked,
                        ),
                      ),
                      if (widget.recent.isNotEmpty)
                        _SidebarItem(
                          title: 'Recently Played',
                          subtitle:
                              'Playlist • ${widget.recent.length} songs',
                          active: currentQueueTitle == 'Recently Played',
                          leading: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: const Color(0xff282828),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              Icons.history_rounded,
                              color: spotifyGreen,
                              size: 22,
                            ),
                          ),
                          onTap: () => widget.onCollection(
                            'Recently Played',
                            items: widget.recent,
                          ),
                        ),
                      for (final pl in userPlaylists)
                        _SidebarItem(
                          title: pl.name,
                          subtitle:
                              'Playlist • ${pl.tracks.length} ${pl.tracks.length == 1 ? 'song' : 'songs'}',
                          active: currentQueueTitle == pl.name,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 46,
                              height: 46,
                              child: pl.coverUrl != null
                                  ? ProgressiveArtwork(
                                      url: pl.coverUrl!,
                                      width: 46,
                                      height: 46,
                                      loadHd: false,
                                    )
                                  : Container(
                                      color: const Color(0xff282828),
                                      child: const Icon(
                                        Icons.queue_music_rounded,
                                        color: spotifyMuted,
                                      ),
                                    ),
                            ),
                          ),
                          onTap: () => widget.onCollection(
                            pl.name,
                            items: pl.tracks,
                            userPlaylist: pl,
                            subtitle: pl.isPublic
                                ? 'Public playlist'
                                : 'Private playlist',
                          ),
                        ),
                      for (final pl in likedPlaylists)
                        _SidebarItem(
                          title: pl.title,
                          subtitle: 'Saved • ${pl.artist}',
                          active: currentQueueTitle == pl.title,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 46,
                              height: 46,
                              child: ProgressiveArtwork(
                                url:
                                    pl.coverUrl ??
                                    'https://i.ytimg.com/vi/${pl.coverVideoId}/hqdefault.jpg',
                                width: 46,
                                height: 46,
                                loadHd: false,
                              ),
                            ),
                          ),
                          onTap: () => widget.onAlbum(pl),
                        ),
                    ],
                    if (_filter == 'All' || _filter == 'Albums')
                      for (final album in widget.albums)
                        _SidebarItem(
                          title: album.title,
                          subtitle: 'Album • ${album.artist}',
                          active: currentQueueTitle == album.title,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 46,
                              height: 46,
                              child: ProgressiveArtwork(
                                url:
                                    album.coverUrl ??
                                    'https://i.ytimg.com/vi/${album.coverVideoId}/hqdefault.jpg',
                                width: 46,
                                height: 46,
                                loadHd: false,
                              ),
                            ),
                          ),
                          onTap: () => widget.onAlbum(album),
                        ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.title,
    required this.subtitle,
    required this.leading,
    required this.onTap,
    this.active = false,
  });

  final String title;
  final String subtitle;
  final Widget leading;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      hoverColor: const Color(0xff1f1f1f),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      leading: leading,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: active ? spotifyGreen : Colors.white,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5, color: spotifyMuted),
      ),
    );
  }
}

class _DesktopCenterLyricsView extends StatelessWidget {
  const _DesktopCenterLyricsView({required this.video});

  final Video video;

  @override
  Widget build(BuildContext context) {
    final fallback =
        ArtworkColorService.instance.cached(video.resolvedArtworkUrl) ??
        const Color(0xff4a1c1c);
    return FutureBuilder<Color>(
      key: ValueKey('desktop_lyrics_bg_${video.resolvedArtworkUrl}'),
      future: ArtworkColorService.instance.getDominantColor(
        video.resolvedArtworkUrl,
        fallback: fallback,
      ),
      initialData: fallback,
      builder: (context, snapshot) {
        final baseColor = snapshot.data ?? fallback;
        final bg = Color.lerp(baseColor, Colors.black, 0.35)!;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          color: bg,
          padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 20),
          child: AnimatedBuilder(
            animation: Listenable.merge([
              PlayerService.instance,
              RoomService.instance,
            ]),
            builder: (context, _) {
              final player = PlayerService.instance;
              final isRoomListener =
                  RoomService.instance.inRoom && !RoomService.instance.isOwner;
              return SyncedLyricsList(
                video: video,
                position: player.position,
                canSeek: !isRoomListener,
                onSeek: player.seekTo,
                autoScroll: true,
                fontSize: 28,
              );
            },
          ),
        );
      },
    );
  }
}

class _DesktopNowPlayingPanel extends StatelessWidget {
  const _DesktopNowPlayingPanel({
    required this.onClose,
    required this.onMore,
  });

  final VoidCallback onClose;
  final ValueChanged<Video> onMore;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      decoration: BoxDecoration(
        color: spotifyBlack,
        borderRadius: BorderRadius.circular(10),
      ),
      child: AnimatedBuilder(
        animation: Listenable.merge([
          PlayerService.instance,
          FavoritesService.instance,
          RoomService.instance,
        ]),
        builder: (context, _) {
          final player = PlayerService.instance;
          final video = player.currentVideo;
          if (video == null) return const SizedBox.shrink();

          final isLiked = FavoritesService.instance.isFavorite(video.id);
          final nextIndex = player.currentIndex + 1;
          final nextTrack =
              (nextIndex >= 0 && nextIndex < player.queue.length)
              ? player.queue[nextIndex]
              : null;
          final room = RoomService.instance.room;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      player.queueTitle.isNotEmpty
                          ? player.queueTitle
                          : 'Now Playing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onClose,
                    tooltip: 'Hide Now Playing',
                    icon: const Icon(
                      Icons.close,
                      size: 18,
                      color: spotifyMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ProgressiveArtwork(
                    url: video.resolvedArtworkUrl,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          video.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          video.artist,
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
                  IconButton(
                    onPressed: () => FavoritesService.instance.toggle(video),
                    tooltip: isLiked ? 'Remove from Liked' : 'Add to Liked',
                    icon: Icon(
                      isLiked
                          ? Icons.check_circle
                          : Icons.add_circle_outline,
                      color: isLiked ? spotifyGreen : Colors.white70,
                      size: 22,
                    ),
                  ),
                  IconButton(
                    onPressed: () => onMore(video),
                    tooltip: 'More options',
                    icon: const Icon(
                      Icons.more_horiz,
                      color: Colors.white70,
                      size: 22,
                    ),
                  ),
                ],
              ),
              if (room != null) ...[
                const SizedBox(height: 14),
                InkWell(
                  onTap: () => showRoomSheet(context),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xff1e1e1e),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: spotifyGreen.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.headphones_rounded,
                          color: spotifyGreen,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${room.ownerName}'s Room",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                '${room.members.length} listening${room.isShared ? ' • Shared' : ''}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: spotifyGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: spotifyMuted,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (nextTrack != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xff1e1e1e),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Next in queue',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                showPlayerQueueSheet(context, player),
                            style: TextButton.styleFrom(
                              foregroundColor: spotifyMuted,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Open queue',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: (RoomService.instance.inRoom &&
                                !RoomService.instance.isOwner)
                            ? null
                            : () => player.playFromQueueIndex(nextIndex),
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: ProgressiveArtwork(
                                url: nextTrack.resolvedArtworkUrl,
                                width: 42,
                                height: 42,
                                loadHd: false,
                                fallbackIconSize: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    nextTrack.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    nextTrack.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: spotifyMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _DesktopPlayerBar extends StatefulWidget {
  const _DesktopPlayerBar({
    required this.showNowPlaying,
    required this.showLyrics,
    required this.onToggleNowPlaying,
    required this.onToggleLyrics,
  });

  final bool showNowPlaying;
  final bool showLyrics;
  final VoidCallback onToggleNowPlaying;
  final VoidCallback onToggleLyrics;

  @override
  State<_DesktopPlayerBar> createState() => _DesktopPlayerBarState();
}

class _DesktopPlayerBarState extends State<_DesktopPlayerBar> {
  double? _dragMs;
  double _lastNonZeroVolume = 1.0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        PlayerService.instance,
        FavoritesService.instance,
        RoomService.instance,
      ]),
      builder: (context, _) {
        final player = PlayerService.instance;
        final video = player.currentVideo;
        final isLiked =
            video != null && FavoritesService.instance.isFavorite(video.id);
        final isRoomListener =
            RoomService.instance.inRoom && !RoomService.instance.isOwner;
        final durationMs = player.duration.inMilliseconds.toDouble();
        final sliderMax = durationMs > 0 ? durationMs : 1.0;
        final rawValue = _dragMs ?? player.position.inMilliseconds.toDouble();
        final sliderValue = rawValue.clamp(0.0, sliderMax);
        final displayPosition = Duration(milliseconds: sliderValue.round());

        return Container(
          height: 80,
          color: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              // Left: Track info
              Expanded(
                flex: 3,
                child: video == null
                    ? const SizedBox.shrink()
                    : Row(
                        children: [
                          InkWell(
                            onTap: widget.onToggleNowPlaying,
                            borderRadius: BorderRadius.circular(6),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: ProgressiveArtwork(
                                url: video.resolvedArtworkUrl,
                                width: 52,
                                height: 52,
                                loadHd: false,
                                fallbackIconSize: 22,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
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
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  video.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: spotifyMuted,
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
                                  ? Icons.check_circle
                                  : Icons.add_circle_outline,
                              color: isLiked ? spotifyGreen : Colors.white70,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
              ),
              // Center: Playback controls + Seekbar
              Expanded(
                flex: 4,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: video == null ? null : player.toggleShuffle,
                          iconSize: 18,
                          visualDensity: VisualDensity.compact,
                          icon: SmartShuffleIcon(
                            mode: player.shuffleMode,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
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
                              : (player.canPrevious ? player.previous : null),
                          iconSize: 24,
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.skip_previous_rounded,
                            color: (!isRoomListener && player.canPrevious)
                                ? Colors.white
                                : Colors.white24,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: video == null
                              ? null
                              : () {
                                  if (RoomService.instance.inRoom &&
                                      RoomService.instance.isOwner) {
                                    RoomService.instance.ownerTogglePlayPause();
                                  } else {
                                    player.togglePlayPause();
                                  }
                                },
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: video == null
                                  ? Colors.white24
                                  : Colors.white,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: player.isLoading
                                ? const SpotifyButtonLoader(
                                    size: 16,
                                    strokeWidth: 2,
                                  )
                                : Icon(
                                    player.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: spotifyBlack,
                                    size: 22,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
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
                              : (player.canNext ? player.next : null),
                          iconSize: 24,
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.skip_next_rounded,
                            color: (!isRoomListener && player.canNext)
                                ? Colors.white
                                : Colors.white24,
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: video == null ? null : player.toggleRepeat,
                          iconSize: 18,
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            player.isRepeatOne
                                ? Icons.repeat_one
                                : Icons.repeat,
                            color: player.isRepeat
                                ? spotifyGreen
                                : Colors.white70,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          _formatClock(displayPosition),
                          style: const TextStyle(
                            color: spotifyMuted,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: isRoomListener
                                ? () {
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
                                  }
                                : null,
                            child: AbsorbPointer(
                              absorbing: isRoomListener,
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 3,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 5,
                                  ),
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 10,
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
                                  value: durationMs > 0 ? sliderValue : 0,
                                  max: sliderMax,
                                  onChangeStart: (durationMs > 0 &&
                                          !isRoomListener)
                                      ? (v) => setState(() => _dragMs = v)
                                      : null,
                                  onChanged: (durationMs > 0 && !isRoomListener)
                                      ? (v) => setState(() => _dragMs = v)
                                      : null,
                                  onChangeEnd:
                                      (durationMs > 0 && !isRoomListener)
                                      ? (v) {
                                          setState(() => _dragMs = null);
                                          player.seekTo(
                                            Duration(milliseconds: v.round()),
                                          );
                                        }
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatClock(player.duration),
                          style: const TextStyle(
                            color: spotifyMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Right: Room, Now Playing toggle, Queue, Volume
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (RoomService.instance.inRoom)
                      IconButton(
                        onPressed: () => showRoomSheet(context),
                        tooltip: 'Open Room',
                        icon: const Icon(
                          Icons.headphones_rounded,
                          color: spotifyGreen,
                          size: 20,
                        ),
                      ),
                    IconButton(
                      onPressed: video == null
                          ? null
                          : widget.onToggleLyrics,
                      tooltip: 'Lyrics',
                      icon: Icon(
                        (video != null && widget.showLyrics)
                            ? Icons.mic_rounded
                            : Icons.mic_none_rounded,
                        size: 20,
                        color: (video != null && widget.showLyrics)
                            ? spotifyGreen
                            : Colors.white70,
                      ),
                    ),
                    IconButton(
                      onPressed: video == null
                          ? null
                          : widget.onToggleNowPlaying,
                      tooltip: 'Now Playing panel',
                      icon: Icon(
                        Icons.view_sidebar_outlined,
                        size: 20,
                        color: (video != null && widget.showNowPlaying)
                            ? spotifyGreen
                            : Colors.white70,
                      ),
                    ),
                    IconButton(
                      onPressed: video == null
                          ? null
                          : () => showPlayerQueueSheet(context, player),
                      tooltip: 'Queue',
                      icon: const Icon(
                        Icons.queue_music_rounded,
                        size: 20,
                        color: Colors.white70,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        if (player.volume > 0) {
                          _lastNonZeroVolume = player.volume;
                          player.setVolume(0);
                        } else {
                          player.setVolume(
                            _lastNonZeroVolume > 0 ? _lastNonZeroVolume : 1.0,
                          );
                        }
                      },
                      tooltip: player.volume == 0 ? 'Unmute' : 'Mute',
                      icon: Icon(
                        player.volume == 0
                            ? Icons.volume_off_rounded
                            : player.volume < 0.5
                            ? Icons.volume_down_rounded
                            : Icons.volume_up_rounded,
                        size: 20,
                        color: Colors.white70,
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 10,
                          ),
                          activeTrackColor: Colors.white,
                          inactiveTrackColor: Colors.white24,
                          thumbColor: Colors.white,
                        ),
                        child: Slider(
                          value: player.volume,
                          onChanged: player.setVolume,
                        ),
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
