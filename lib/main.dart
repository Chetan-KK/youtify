import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'models/media_models.dart';
import 'screens/player_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/room_screen.dart';
import 'services/app_settings_service.dart';
import 'services/artwork_color_service.dart';
import 'services/auth_service.dart';
import 'services/availability_service.dart';
import 'services/favorites_service.dart';
import 'services/liked_playlists_service.dart';
import 'services/player_service.dart';
import 'services/recent_searches_service.dart';
import 'services/room_service.dart';
import 'services/update_service.dart';
import 'services/user_playlists_service.dart';
import 'widgets/playlist_sheets.dart';
import 'widgets/progressive_artwork.dart';
import 'widgets/spotify_ui.dart';

const green = Color(0xff1ed760);
const black = Color(0xff121212);
const surface = Color(0xff242424);
const muted = Color(0xffb3b3b3);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  await AuthService.instance.init();
  await AppSettingsService.instance.init();
  await FavoritesService.instance.init();
  await LikedPlaylistsService.instance.init();
  await UserPlaylistsService.instance.init();
  await RecentSearchesService.instance.init();
  await PlayerService.instance.init();
  runApp(const YoutifyApp());
}

const demoVideos = <Video>[
  Video(
    id: 'kJQP7kiw5Fk',
    title: 'Despacito',
    artist: 'Luis Fonsi, Daddy Yankee',
    views: '8.6B views',
  ),
  Video(
    id: 'JGwWNGJdvx8',
    title: 'Shape of You',
    artist: 'Ed Sheeran',
    views: '6.3B views',
  ),
  Video(
    id: 'RgKAFK5djSk',
    title: 'See You Again',
    artist: 'Wiz Khalifa, Charlie Puth',
    views: '6.2B views',
  ),
  Video(
    id: 'CevxZvSJLk8',
    title: 'Roar',
    artist: 'Katy Perry',
    views: '4.1B views',
  ),
  Video(
    id: 'YQHsXMglC9A',
    title: 'Hello',
    artist: 'Adele',
    views: '3.2B views',
  ),
  Video(
    id: 'OPf0YbXqDm0',
    title: 'Uptown Funk',
    artist: 'Mark Ronson, Bruno Mars',
    views: '5.1B views',
  ),
];

const quickMixAlbums = <MusicAlbum>[
  MusicAlbum(
    playlistId: 'PL4fGSI1pDJn6puJdseH2Rt9sMvt9E2M4i',
    title: 'Top 100 Songs Global',
    artist: 'YouTube Music',
    coverVideoId: 'Ddm7VUgw5Vw',
  ),
  MusicAlbum(
    playlistId: 'PLMC9KNkIncKtPzgY-5rmhvj7fax8fdxoj',
    title: 'Timeless Pop Hits',
    artist: 'Pop Music',
    coverVideoId: 'kPa7bsKwL-c',
  ),
  MusicAlbum(
    playlistId: 'PLWEYu6iG-sMP9wz5E5D7vtu7G2ySnSuI1',
    title: 'Hip-Hop Workout',
    artist: 'Trap & Rap',
    coverVideoId: 'B3mw55tZKIw',
  ),
  MusicAlbum(
    playlistId: 'PLafSq5UblCNWzrBiEOwBeIdoU8AFXfTqp',
    title: 'Old Songs Classics',
    artist: 'Evergreen Hindi',
    coverVideoId: 'yIzCBU0_LyY',
  ),
  MusicAlbum(
    playlistId: 'PLrEnWoR732-BHrPp_Pm8_VleD68f9s14-',
    title: 'Popular Right Now',
    artist: 'YouTube Trending',
    coverVideoId: 'ftaXMKV3ffE',
  ),
  MusicAlbum(
    playlistId: 'PL8A83124F1D79BD4F',
    title: 'All-Time Legends',
    artist: 'Most Viewed',
    coverVideoId: 'kJQP7kiw5Fk',
  ),
  MusicAlbum(
    playlistId: 'PLWEYu6iG-sMMFQt9awzCT-YV2senpNup3',
    title: 'Gym & Motivation',
    artist: 'Energy Mix',
    coverVideoId: 'Nk4hketMT0M',
  ),
];

const topMixAlbums = <MusicAlbum>[
  MusicAlbum(
    playlistId: 'PLDIoUOhQQPlWm_njQtKkNIk5RYSGgzomm',
    title: 'My Mix Songs',
    artist: 'Chillax',
    coverVideoId: 'byxFUKxhT3s',
  ),
  MusicAlbum(
    playlistId: 'PLgzTt0k8mXzEk586ze4BjvDXR7c-TUSnx',
    title: 'Top 50 Global Mix',
    artist: 'Weekly Update',
    coverVideoId: 'aAkMkVFwAoo',
  ),
  MusicAlbum(
    playlistId: 'PLMC9KNkIncKvYin_USF1qoJQnIyMAfRxl',
    title: 'Throwback Pop Mix',
    artist: 'All-Time Favorites',
    coverVideoId: 'JGwWNGJdvx8',
  ),
  MusicAlbum(
    playlistId: 'PL4fGSI1pDJn6O1LS0XSdF3RyO0Rq_LDeI',
    title: 'US Top 100 Mix',
    artist: 'Charts',
    coverVideoId: 'nUsrYVxrDwI',
  ),
  MusicAlbum(
    playlistId: 'PLWEYu6iG-sMNugjqMCd-P3sxiOgERRWIv',
    title: 'Uplifting & Acoustic',
    artist: 'Feel Good',
    coverVideoId: 'w_dmpFSyiaI',
  ),
];

const demoAlbums = <MusicAlbum>[
  MusicAlbum(
    playlistId: 'PLDIoUOhQQPlXr63I_vwF9GD8sAKh77dWU',
    title: 'Top Songs 2026',
    artist: 'Chillax',
    coverVideoId: 'Rt9tW3cMLhI',
  ),
  MusicAlbum(
    playlistId: 'PLO7-VO1D0_6MlO4UxJWFBUq3U-7zoIBf7',
    title: "Today's Top Hits",
    artist: 'Lit Trending Music',
    coverVideoId: 'ko70cExuzZM',
  ),
  MusicAlbum(
    playlistId: 'PLFcGX84jKOu5_K-w5jo9KkmrVvWzBMv-F',
    title: 'Global Trending Hits',
    artist: 'MusicCharts Trending',
    coverVideoId: 'lk5Tg6RB5ew',
  ),
  MusicAlbum(
    playlistId: 'PL4fGSI1pDJn5kI81J1fYWK5eZRl1zJ5kM',
    title: 'Top 100 Music Videos',
    artist: 'Global Charts',
    coverVideoId: 'fcnDmrtj6Sk',
  ),
  MusicAlbum(
    playlistId: 'PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI',
    title: 'Popular Music Videos',
    artist: 'YouTube Music',
    coverVideoId: 'fOT0BUpITw8',
  ),
];

class YoutifyApp extends StatelessWidget {
  const YoutifyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Youtify',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: black,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        brightness: Brightness.dark,
      ),
      splashColor: Colors.transparent,
    ),
    home: const YoutifyShell(),
  );
}

class YoutifyShell extends StatefulWidget {
  const YoutifyShell({super.key});
  @override
  State<YoutifyShell> createState() => _YoutifyShellState();
}

class _YoutifyShellState extends State<YoutifyShell> {
  final _navKeys = List.generate(3, (_) => GlobalKey<NavigatorState>());
  final _tabBackGuard = _TabBackGuard();
  late final _tabNavObservers = List.generate(
    3,
    (_) => _TabRouteObserver(_tabBackGuard),
  );
  final searchController = TextEditingController();
  List<Video> videos = demoVideos;
  List<MusicAlbum> albums = demoAlbums;
  List<MusicAlbum> searchAlbums = const [];
  List<PublicPlaylistResult> searchCommunityPlaylists = const [];
  final albumTracks = <String, List<Video>>{};
  final albumNextPageTokens = <String, String?>{};
  Video? activeVideo;
  String query = '';
  String? searchError;
  bool loading = false;
  int tab = 0;
  final recent = <Video>[];
  bool loadingCatalog = false;

  Set<String> get liked => FavoritesService.instance.ids;

  @override
  void initState() {
    super.initState();
    _checkForAppUpdate();
    RoomService.instance.addListener(_onGlobalRoomChange);
  }

  void _onGlobalRoomChange() {
    if (!mounted) return;
    final msg = RoomService.instance.consumeEndedMessage();
    if (msg != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      });
    }
  }

  Future<void> _checkForAppUpdate() async {
    final update = await UpdateService.instance.checkForUpdate();
    if (!mounted || update == null) return;
    await showAppUpdateDialog(context, update);
  }

  Future<void> searchVideos(String value) async {
    final search = value.trim();
    setState(() {
      query = search;
      searchError = null;
      tab = 1;
    });
    final playlistId = _playlistIdFrom(search);
    if (playlistId != null) {
      final videoId = Uri.tryParse(search)?.queryParameters['v'];
      final knownAlbum = albums
          .where((album) => album.playlistId == playlistId)
          .firstOrNull;
      final album =
          knownAlbum ??
          MusicAlbum(
            playlistId: playlistId,
            title: 'YouTube Playlist',
            artist: 'YouTube Music',
            coverVideoId: videoId ?? demoAlbums.first.coverVideoId,
          );
      openAlbum(album);
      return;
    }
    if (search.isEmpty) return;
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) {
      setState(() => videos = demoVideos);
      return;
    }
    setState(() {
      loading = true;
      searchAlbums = const [];
      searchCommunityPlaylists = const [];
    });
    try {
      final uri = Uri.parse('$base/youtube/search')
          .replace(queryParameters: {'q': search});
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        String? serverErr;
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            serverErr = decoded['error'] as String?;
          }
        } catch (_) {}
        throw Exception(
          serverErr != null && serverErr.isNotEmpty
              ? serverErr
              : 'Search failed (${response.statusCode}).',
        );
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final found = (data['videos'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(Video.fromJson)
          .where((v) => v.id.isNotEmpty)
          .toList();
      final foundAlbums = (data['albums'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(MusicAlbum.fromJson)
          .where((a) => a.playlistId.isNotEmpty)
          .toList();
      final foundCommunity = (data['communityPlaylists'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(PublicPlaylistResult.fromJson)
          .where((p) => p.id.isNotEmpty && p.tracks.isNotEmpty)
          .toList();
      if (mounted) {
        setState(() {
          videos = found;
          searchAlbums = foundAlbums;
          searchCommunityPlaylists = foundCommunity;
          if (foundAlbums.isNotEmpty) {
            albums = foundAlbums;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          searchError = e.toString().replaceFirst('Exception: ', '');
          videos = demoVideos;
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String? _playlistIdFrom(String input) {
    final uri = Uri.tryParse(input);
    final playlistId = uri?.queryParameters['list'];
    if (playlistId != null && playlistId.isNotEmpty) return playlistId;
    final match = RegExp(r'(?:list=)([A-Za-z0-9_-]+)').firstMatch(input);
    return match?.group(1);
  }

  Future<
    ({
      String? title,
      String? subtitle,
      String? coverVideoId,
      List<Video> tracks,
      String? nextPageToken,
    })
  >
  _loadAlbumPage(MusicAlbum album, String? pageToken) async {
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) {
      final preview = [
        Video(
          id: album.coverVideoId,
          title: 'Playlist preview',
          artist: album.artist,
        ),
      ];
      albumTracks[album.playlistId] = preview;
      albumNextPageTokens[album.playlistId] = null;
      return (
        title: album.title,
        subtitle: 'Configure AUTH_API_URL to load every song in this playlist.',
        coverVideoId: album.coverVideoId,
        tracks: preview,
        nextPageToken: null,
      );
    }

    final params = <String, String>{'id': album.playlistId};
    if (pageToken != null) {
      params['pageToken'] = pageToken;
    }
    final uri = Uri.parse('$base/youtube/playlist')
        .replace(queryParameters: params);
    final response = await http.get(uri).timeout(const Duration(seconds: 12));

    if (response.statusCode != 200) {
      if (response.statusCode == 404 || response.statusCode == 403) {
        AvailabilityService.instance.markPlaylistUnavailable(album.playlistId);
      }
      throw Exception('Could not load the songs in this playlist.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final resolvedTitle = (data['title'] as String?) ?? album.title;
    final resolvedArtist = (data['artist'] as String?) ?? album.artist;
    final pageTracks = (data['tracks'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Video.fromJson)
        .where((v) => v.id.isNotEmpty)
        .toList();
    final nextToken = data['nextPageToken'] as String?;
    final existing = pageToken == null
        ? <Video>[]
        : (albumTracks[album.playlistId] ?? <Video>[]);
    final combined = [...existing, ...pageTracks];
    final resolvedCoverId = combined.isNotEmpty
        ? combined.first.id
        : (data['coverVideoId'] as String? ?? album.coverVideoId);

    if (mounted) {
      setState(() {
        albums = [
          ...albums.where((item) => item.playlistId != album.playlistId),
          MusicAlbum(
            playlistId: album.playlistId,
            title: resolvedTitle,
            artist: resolvedArtist,
            coverVideoId: resolvedCoverId,
            coverUrl: album.coverUrl,
          ),
        ];
        albumTracks[album.playlistId] = combined;
        albumNextPageTokens[album.playlistId] = nextToken;
      });
    }

    return (
      title: resolvedTitle,
      subtitle: 'Playlist · $resolvedArtist',
      coverVideoId: resolvedCoverId,
      tracks: pageTracks,
      nextPageToken: nextToken,
    );
  }

  void openAlbum(MusicAlbum album) {
    final cachedTracks = albumTracks[album.playlistId] ?? const <Video>[];
    final cachedNextToken = albumNextPageTokens[album.playlistId];
    final currentAlbum =
        albums
            .where((item) => item.playlistId == album.playlistId)
            .firstOrNull ??
        album;
    _activeNav.push(
      MaterialPageRoute<void>(
        builder: (_) => CollectionScreen(
          title: currentAlbum.title,
          subtitle: 'Playlist · ${currentAlbum.artist}',
          videos: cachedTracks,
          coverVideoId: currentAlbum.coverVideoId,
          coverUrl: currentAlbum.coverUrl,
          initialNextPageToken: cachedNextToken,
          album: currentAlbum,
          onLoadPage: (pageToken) => _loadAlbumPage(currentAlbum, pageToken),
          onPlay: play,
          onMore: showSongMenu,
          onMoreInPlaylist: (video, pl) =>
              showSongMenu(video, fromPlaylist: pl),
          onSelectTab: _selectTab,
        ),
      ),
    );
  }

  NavigatorState get _activeNav =>
      _navKeys[tab].currentState ?? Navigator.of(context);

  void _selectTab(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (index == tab) {
      _navKeys[index].currentState?.popUntil((route) => route.isFirst);
    } else {
      setState(() => tab = index);
    }
  }

  void play(Video video, {List<Video>? queue, String? queueTitle}) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (RoomService.instance.inRoom) {
      if (RoomService.instance.isOwner) {
        setState(() {
          activeVideo = video;
          recent.removeWhere((item) => item.id == video.id);
          recent.insert(0, video);
        });
        RoomService.instance.ownerPlayExternal(
          video,
          queue: queue,
          title: queueTitle,
        );
        Navigator.of(context).push(PlayerScreen.route());
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Only the host can change songs in this room.'),
            ),
          );
      }
      return;
    }
    setState(() {
      activeVideo = video;
      recent.removeWhere((item) => item.id == video.id);
      recent.insert(0, video);
    });
    PlayerService.instance.playTrack(
      video,
      queue: queue,
      queueTitle: queueTitle,
    );
    Navigator.of(context).push(PlayerScreen.route());
  }

  void openCollection(
    String title, {
    List<Video>? items,
    UserPlaylist? userPlaylist,
    String? subtitle,
  }) {
    final collection =
        items ??
        (title == 'Liked Songs'
            ? FavoritesService.instance.items
            : title.toLowerCase().contains('recent') && recent.isNotEmpty
            ? recent
            : videos);
    _activeNav.push(
      MaterialPageRoute<void>(
        builder: (_) => CollectionScreen(
          title: title,
          subtitle: subtitle,
          videos: collection,
          userPlaylist: userPlaylist,
          onPlay: play,
          onMore: showSongMenu,
          onMoreInPlaylist: (video, pl) =>
              showSongMenu(video, fromPlaylist: pl),
          onSelectTab: _selectTab,
        ),
      ),
    );
  }

  void showSongMenu(Video video, {UserPlaylist? fromPlaylist}) {
    final isFavorite = FavoritesService.instance.isFavorite(video.id);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: AnimatedBuilder(
            animation: AuthService.instance,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.play_arrow),
                  title: Text(
                    'Play ${video.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    play(video);
                  },
                ),
                if (isFavorite)
                  ListTile(
                    leading: const Icon(Icons.favorite, color: spotifyGreen),
                    title: const Text('Remove from Liked Songs'),
                    onTap: () {
                      FavoritesService.instance.toggle(video);
                      Navigator.pop(context);
                      ScaffoldMessenger.of(this.context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              'Removed "${video.title}" from Liked Songs',
                            ),
                          ),
                        );
                    },
                  ),
                if (fromPlaylist != null)
                  ListTile(
                    leading: const Icon(
                      Icons.playlist_remove,
                      color: Colors.redAccent,
                    ),
                    title: Text(
                      'Remove from ${fromPlaylist.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () async {
                      Navigator.pop(context);
                      await UserPlaylistsService.instance.removeTrack(
                        fromPlaylist.id,
                        video.id,
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(this.context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              'Removed "${video.title}" from "${fromPlaylist.name}"',
                            ),
                          ),
                        );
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
                  title: const Text('Add to queue'),
                  onTap: () {
                    PlayerService.instance.addToQueue(video);
                    if (RoomService.instance.inRoom &&
                        RoomService.instance.isOwner) {
                      RoomService.instance.ownerAddTrack(video);
                    }
                    Navigator.pop(context);
                    ScaffoldMessenger.of(this.context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text('Added "${video.title}" to queue'),
                        ),
                      );
                  },
                ),
                ListTile(
                  enabled: AuthService.instance.isAuthenticated,
                  leading: const Icon(Icons.meeting_room_outlined),
                  title: const Text('Start in a room'),
                  subtitle: !AuthService.instance.isAuthenticated
                      ? const Text(
                          'Log in to start a room',
                          style: TextStyle(color: muted, fontSize: 12),
                        )
                      : null,
                  onTap: !AuthService.instance.isAuthenticated
                      ? null
                      : () {
                          Navigator.pop(context);
                          startListeningRoom(
                            this.context,
                            title: video.title,
                            tracks: [video],
                          );
                        },
                ),
                ListTile(
                  leading: const Icon(Icons.ios_share),
                  title: const Text('Share'),
                  onTap: () {
                    Navigator.pop(context);
                    showShare(video);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void showShare(Video video) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Share track',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),
              SelectableText(
                'https://youtu.be/${video.id}',
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => launchUrl(
                  Uri.https('www.youtube.com', '/watch', {'v': video.id}),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open on YouTube'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // False while the player or a sheet covers the shell on the root navigator.
    _tabBackGuard.shellIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
  }

  @override
  void dispose() {
    RoomService.instance.removeListener(_onGlobalRoomChange);
    searchController.dispose();
    _tabBackGuard.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 850;
    final pages = [
      HomeTab(
        videos: videos,
        recentVideos: recent,
        albums: albums,
        loadingCatalog: loadingCatalog,
        onPlay: play,
        onMore: showSongMenu,
        onAlbum: openAlbum,
        onCollection: openCollection,
        onSeeAllLibrary: () => _selectTab(2),
        onSettings: _openSettings,
        onProfile: _openProfile,
      ),
      SearchTab(
        controller: searchController,
        videos: videos,
        albums: searchAlbums,
        communityPlaylists: searchCommunityPlaylists,
        query: query,
        error: searchError,
        loading: loading,
        onSearch: searchVideos,
        onPlay: play,
        onMore: showSongMenu,
        onCollection: openCollection,
        onAlbum: openAlbum,
      ),
      LibraryTab(
        videos: videos,
        albums: albums,
        liked: liked,
        onPlay: play,
        onMore: showSongMenu,
        onAlbum: openAlbum,
        onCollection: openCollection,
        onSettings: _openSettings,
        onProfile: _openProfile,
      ),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        FocusManager.instance.primaryFocus?.unfocus();
        final nav = _navKeys[tab].currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
          return;
        }
        if (tab != 0) {
          setState(() => tab = 0);
          return;
        }
        SystemNavigator.pop();
      },
      child: Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Row(
            children: [
              if (wide)
                _SideNavigation(
                  selected: tab,
                  onSelect: _selectTab,
                  onProfile: _openProfile,
                  onSettings: _openSettings,
                  onCollection: openCollection,
                ),
              Expanded(
                child: _TabPages(
                  pages: pages,
                  child: IndexedStack(
                    index: tab,
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        Navigator(
                          key: _navKeys[i],
                          observers: [_tabNavObservers[i]],
                          // Read the page through _TabPages so the tab root
                          // rebuilds with fresh state (search results, etc.)
                          // instead of the widget captured on first build.
                          onGenerateRoute: (_) => MaterialPageRoute<void>(
                            builder: (context) => _TabPages.of(context)[i],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _AppBottomBar(
          selectedTab: tab,
          onSelectTab: _selectTab,
          showNav: !wide,
        ),
      ),
    );
  }

  void _push(Widget page) =>
      _activeNav.push(MaterialPageRoute<void>(builder: (_) => page));
  void _openSettings() => _push(const SettingsScreen());
  void _openProfile() => _push(
    UserProfileScreen(
      likedCount: liked.length,
      recentCount:
          AuthService.instance.currentUser?.playedCount ?? recent.length,
      onOpenSettings: _openSettings,
      onOpenTaste: () => _push(const TasteSetupScreen()),
      bottomMiniPlayer: const _MiniPlayer(),
    ),
  );
}

/// Hands the shell's current tab pages to the root route of each tab's
/// nested navigator. Those routes are created once, so without this they would
/// keep showing the page widgets from the very first build.
class _TabPages extends InheritedWidget {
  const _TabPages({required this.pages, required super.child});

  final List<Widget> pages;

  static List<Widget> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TabPages>()!.pages;

  @override
  bool updateShouldNotify(_TabPages oldWidget) => pages != oldWidget.pages;
}

/// Keeps tab routes from claiming Android predictive-back gestures while
/// something (player, bottom sheet) covers the shell on the root navigator.
///
/// A route's `isCurrent` is scoped to its own navigator, so a page in a tab's
/// nested navigator still thinks it is on top when the player is pushed on the
/// root navigator. It would then take the back gesture and pop itself behind
/// the player. Registering this entry on each tab route makes its
/// `popGestureEnabled` false while the shell is covered, so the gesture falls
/// through to the root navigator and closes the covering route instead.
class _TabBackGuard extends PopEntry<Object?> {
  final _canPop = ValueNotifier<bool>(true);

  set shellIsCurrent(bool value) => _canPop.value = value;

  @override
  ValueListenable<bool> get canPopNotifier => _canPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {}

  void dispose() => _canPop.dispose();
}

class _TabRouteObserver extends NavigatorObserver {
  _TabRouteObserver(this.guard);
  final _TabBackGuard guard;

  void _attach(Route<dynamic>? route) {
    if (route is ModalRoute) route.registerPopEntry(guard);
  }

  void _detach(Route<dynamic>? route) {
    if (route is ModalRoute) route.unregisterPopEntry(guard);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _attach(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _detach(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _detach(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _detach(oldRoute);
    _attach(newRoute);
  }
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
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
    leading: Icon(icon, color: selected == index ? Colors.white : muted),
    title: Text(
      title,
      style: TextStyle(
        color: selected == index ? Colors.white : muted,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
    onTap: () => onSelect(index),
  );
  Widget _textItem(String title, VoidCallback onTap) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    dense: true,
    title: Text(title, style: const TextStyle(fontSize: 12, color: muted)),
    onTap: onTap,
  );
}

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
  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverToBoxAdapter(child: _HomeTopBar(onProfile: onProfile)),
      AnimatedBuilder(
        animation: Listenable.merge([
          LikedPlaylistsService.instance,
          AvailabilityService.instance,
        ]),
        builder: (context, _) {
          final likedPlaylists = LikedPlaylistsService.instance.items;
          if (likedPlaylists.isNotEmpty) {
            AvailabilityService.instance.checkPlaylists(
              likedPlaylists.map((a) => a.playlistId),
            );
          }
          final seenIds = <String>{};
          final quickAlbums = <MusicAlbum>[];
          for (final item in [...likedPlaylists, ...quickMixAlbums]) {
            if (seenIds.add(item.playlistId)) {
              quickAlbums.add(item);
              if (quickAlbums.length == 7) break;
            }
          }
          final showQuickSkeleton = loadingCatalog && quickAlbums.isEmpty;
          return SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            sliver: SliverGrid.builder(
              itemCount: showQuickSkeleton ? 8 : 1 + quickAlbums.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: MediaQuery.sizeOf(context).width > 650 ? 3 : 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 3.1,
              ),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return _LikedQuickTile(
                    onTap: () => onCollection('Liked Songs'),
                  );
                }
                if (showQuickSkeleton) {
                  return const _QuickTileSkeleton();
                }
                final album = quickAlbums[i - 1];
                final unavailable = AvailabilityService.instance
                    .isPlaylistUnavailable(album.playlistId);
                return _QuickTile(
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
        child: _SectionHeading(
          title: 'Your top mixes',
          onSeeAll: () => onCollection('Your top mixes'),
        ),
      ),
      SliverToBoxAdapter(
        child: loadingCatalog && topMixAlbums.isEmpty
            ? const _ShelfSkeleton()
            : _AlbumShelf(albums: topMixAlbums, onTap: onAlbum),
      ),
      SliverToBoxAdapter(
        child: _SectionHeading(
          title: 'Albums & playlists',
          onSeeAll: () => onCollection('Albums & playlists'),
        ),
      ),
      SliverToBoxAdapter(
        child: loadingCatalog && albums.isEmpty
            ? const _ShelfSkeleton()
            : _AlbumShelf(albums: albums, onTap: onAlbum),
      ),
      SliverToBoxAdapter(
        child: _SectionHeading(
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
          itemBuilder: (_, _) => const _TrackSkeletonRow(),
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
                return _TrackRow(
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
        child: _SectionHeading(
          title: 'Trending tracks',
          onSeeAll: () => onCollection('Trending tracks', items: videos),
        ),
      ),
      if (loadingCatalog && videos.isEmpty)
        SliverList.builder(
          itemCount: 6,
          itemBuilder: (_, _) => const _TrackSkeletonRow(),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 180),
          sliver: SliverList.builder(
            itemCount: videos.length,
            itemBuilder: (context, i) {
              final video = videos[i];
              return _TrackRow(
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
  const _HomeTopBar({required this.onProfile});
  final VoidCallback onProfile;
  @override
  State<_HomeTopBar> createState() => _HomeTopBarState();
}

Future<void> showAppUpdateDialog(BuildContext context, AppUpdateInfo update) {
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xff1c1c1c),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                'assets/logo.png',
                width: 56,
                height: 56,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Update available',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                style: const TextStyle(color: muted, fontSize: 13),
                children: [
                  const TextSpan(text: 'New version: '),
                  TextSpan(
                    text: update.displayTag,
                    style: const TextStyle(
                      color: green,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Current: ${UpdateService.displayVersion}',
              style: const TextStyle(color: Colors.white38, fontSize: 11.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: black,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  launchUrl(
                    Uri.parse(update.apkDownloadUrl ?? update.releaseUrl),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: const Text(
                  'Update now',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Not now',
                style: TextStyle(
                  color: muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _HomeTopBarState extends State<_HomeTopBar> {
  String selected = 'All';

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
    child: Row(
      children: [
        InkWell(
          onTap: widget.onProfile,
          borderRadius: BorderRadius.circular(20),
          child: AnimatedBuilder(
            animation: AuthService.instance,
            builder: (context, _) {
              final user = AuthService.instance.currentUser;
              return CircleAvatar(
                radius: 17,
                backgroundColor: user != null ? green : const Color(0xff444444),
                child: user != null
                    ? Text(
                        user.initials,
                        style: const TextStyle(
                          color: black,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      )
                    : const Icon(Icons.person, size: 19),
              );
            },
          ),
        ),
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
                      color: green,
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
        color: selected ? green : const Color(0xff282828),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: selected ? black : Colors.white,
        ),
      ),
    ),
  );
}

class SearchTab extends StatefulWidget {
  const SearchTab({
    super.key,
    required this.controller,
    required this.videos,
    required this.albums,
    this.communityPlaylists = const [],
    required this.query,
    required this.error,
    required this.loading,
    required this.onSearch,
    required this.onPlay,
    required this.onMore,
    required this.onCollection,
    required this.onAlbum,
  });
  final TextEditingController controller;
  final List<Video> videos;
  final List<MusicAlbum> albums;
  final List<PublicPlaylistResult> communityPlaylists;
  final String query;
  final String? error;
  final bool loading;
  final ValueChanged<String> onSearch;
  final void Function(Video video, {List<Video>? queue, String? queueTitle})
  onPlay;
  final ValueChanged<Video> onMore;
  final void Function(
    String, {
    List<Video>? items,
    UserPlaylist? userPlaylist,
    String? subtitle,
  })
  onCollection;
  final ValueChanged<MusicAlbum> onAlbum;
  static const genres = <(String, Color)>[
    ('Pop', Color(0xffe13300)),
    ('Hip-Hop', Color(0xff7358ff)),
    ('Rock', Color(0xffe8115b)),
    ('Chill', Color(0xff27856a)),
    ('Workout', Color(0xff1e3264)),
    ('Focus', Color(0xff503750)),
    ('New releases', Color(0xff8d67ab)),
    ('Throwbacks', Color(0xffba5d07)),
  ];

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _focusNode
      ..removeListener(_handleFocusChange)
      ..dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted && _focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  bool get _isSearchActive => _focused || widget.query.isNotEmpty;

  Widget _buildSongSliver(List<Video> items, int indexOffset) {
    return SliverList.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final video = items[i];
        return _TrackRow(
          index: indexOffset + i,
          video: video,
          onTap: () {
            RecentSearchesService.instance.add(video);
            widget.onPlay(
              video,
              queue: widget.videos,
              queueTitle: 'Search: ${widget.query}',
            );
          },
          onMore: () => widget.onMore(video),
        );
      },
    );
  }

  List<Widget> _buildSearchResultSlivers() {
    final playlistCards = <_SearchPlaylistCard>[];
    for (final pl in widget.communityPlaylists.take(2)) {
      playlistCards.add(
        _SearchPlaylistCard(
          title: pl.name,
          subtitle:
              'By ${pl.ownerName} · ${pl.trackCount} ${pl.trackCount == 1 ? 'song' : 'songs'}',
          coverVideoId: pl.coverVideoId,
          coverUrl: pl.coverUrl,
          isCommunity: true,
          onTap: () => widget.onCollection(
            pl.name,
            items: pl.tracks,
            userPlaylist: UserPlaylistsService.instance.byId(pl.id),
            subtitle: 'Public Playlist · by ${pl.ownerName}',
          ),
        ),
      );
    }
    if (playlistCards.length < 2) {
      for (final album in widget.albums.take(2 - playlistCards.length)) {
        playlistCards.add(
          _SearchPlaylistCard(
            title: album.title,
            subtitle: 'Playlist · ${album.artist}',
            coverVideoId: album.coverVideoId,
            coverUrl: album.coverUrl,
            isCommunity: false,
            onTap: () => widget.onAlbum(album),
          ),
        );
      }
    }

    if (widget.videos.isEmpty && playlistCards.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'No songs found',
                style: TextStyle(color: muted, fontSize: 14),
              ),
            ),
          ),
        ),
      ];
    }

    final firstSongs = widget.videos.take(5).toList();
    final remainingSongs = widget.videos.length > 5
        ? widget.videos.skip(5).toList()
        : const <Video>[];

    return [
      if (firstSongs.isNotEmpty)
        SliverPadding(
          padding: EdgeInsets.only(
            top: 6,
            bottom: (playlistCards.isEmpty && remainingSongs.isEmpty) ? 180 : 4,
          ),
          sliver: _buildSongSliver(firstSongs, 0),
        ),
      if (playlistCards.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              firstSongs.isNotEmpty ? 12 : 8,
              14,
              remainingSongs.isEmpty ? 180 : 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Playlists',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      TextButton(
                        onPressed: _openAllPlaylistResults,
                        style: TextButton.styleFrom(
                          foregroundColor: muted,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Show all',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: playlistCards[0]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: playlistCards.length > 1
                          ? playlistCards[1]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      if (remainingSongs.isNotEmpty)
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 180),
          sliver: _buildSongSliver(remainingSongs, 5),
        ),
    ];
  }

  void _openAllPlaylistResults() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaylistSearchResultsScreen(
          query: widget.query,
          initialCommunityPlaylists: widget.communityPlaylists,
          initialAlbums: widget.albums,
          onCollection: widget.onCollection,
          onAlbum: widget.onAlbum,
        ),
      ),
    );
  }

  void _exitSearch() {
    _focusNode.unfocus();
    widget.controller.clear();
    widget.onSearch('');
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(
    controller: _scrollController,
    slivers: [
      SliverToBoxAdapter(
        child: AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedOpacity(
            opacity: _isSearchActive ? 0 : 1,
            duration: const Duration(milliseconds: 180),
            child: _isSearchActive
                ? const SizedBox(width: double.infinity, height: 0)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 16, 18),
                    child: Row(
                      children: [
                        const Text(
                          'Search',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => showJoinRoomDialog(context),
                          icon: const Icon(
                            Icons.meeting_room_outlined,
                            size: 16,
                            color: green,
                          ),
                          label: const Text(
                            'Join room',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            backgroundColor: surface,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            _isSearchActive ? 8 : 16,
            _isSearchActive ? 12 : 0,
            16,
            8,
          ),
          child: Row(
            children: [
              if (_isSearchActive)
                IconButton(
                  onPressed: _exitSearch,
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                ),
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: TextField(
                    focusNode: _focusNode,
                    controller: widget.controller,
                    onSubmitted: widget.onSearch,
                    textAlignVertical: TextAlignVertical.center,
                    style: const TextStyle(
                      color: black,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'What do you want to listen to?',
                      hintStyle: const TextStyle(
                        color: Color(0xff535353),
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(Icons.search, color: black),
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: widget.controller,
                        builder: (context, value, _) {
                          if (value.text.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () {
                                  widget.controller.clear();
                                  widget.onSearch('');
                                },
                                icon: const Icon(
                                  Icons.close,
                                  color: black,
                                  size: 20,
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  _focusNode.unfocus();
                                  widget.onSearch(widget.controller.text);
                                },
                                icon: const Icon(
                                  Icons.arrow_forward,
                                  color: black,
                                  size: 20,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (widget.error != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              widget.error!,
              style: const TextStyle(color: Colors.orangeAccent),
            ),
          ),
        ),
      if (widget.loading && widget.query.isNotEmpty)
        SliverList.builder(
          itemCount: 8,
          itemBuilder: (_, _) => const _TrackSkeletonRow(),
        )
      else if (widget.query.isNotEmpty) ...[
        ..._buildSearchResultSlivers(),
      ] else if (_isSearchActive)
        AnimatedBuilder(
          animation: Listenable.merge([
            RecentSearchesService.instance,
            PlayerService.instance,
          ]),
          builder: (context, _) {
            final recents = RecentSearchesService.instance.items;
            if (recents.isEmpty) {
              return const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 32, 20, 20),
                  child: Column(
                    children: [
                      Text(
                        'Play what you love',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Songs you search and play will appear here.',
                        style: TextStyle(color: muted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              );
            }
            return SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 12, 6),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Recents',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: RecentSearchesService.instance.clear,
                          child: const Text(
                            'Clear',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 180),
                  sliver: SliverList.builder(
                    itemCount: recents.length,
                    itemBuilder: (context, i) {
                      final video = recents[i];
                      final player = PlayerService.instance;
                      final isCurrent = player.currentVideo?.id == video.id;
                      final isPlaying = isCurrent && player.isPlaying;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 2,
                        ),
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
                                      color: green,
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
                            fontSize: 13.5,
                            fontWeight: isCurrent
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isCurrent ? green : null,
                          ),
                        ),
                        subtitle: Text(
                          video.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                        trailing: IconButton(
                          onPressed: () =>
                              RecentSearchesService.instance.remove(video.id),
                          icon: const Icon(Icons.close, color: muted, size: 18),
                        ),
                        onTap: () {
                          RecentSearchesService.instance.add(video);
                          widget.onPlay(
                            video,
                            queue: recents,
                            queueTitle: 'Recents',
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        )
      else ...[
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 24, 16, 12),
            child: Text(
              'Browse all',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          sliver: SliverGrid.count(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.75,
            children: SearchTab.genres
                .map(
                  (genre) => Ink(
                    decoration: BoxDecoration(
                      color: genre.$2,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: InkWell(
                      onTap: () {
                        final q = '${genre.$1} music';
                        widget.controller.text = q;
                        _focusNode.unfocus();
                        if (_scrollController.hasClients) {
                          _scrollController.jumpTo(0);
                        }
                        widget.onSearch(q);
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Stack(
                          children: [
                            Text(
                              genre.$1,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Positioned(
                              right: -12,
                              bottom: -17,
                              child: Icon(
                                Icons.album,
                                size: 67,
                                color: Color(0x55777777),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        SliverToBoxAdapter(
          child: _SectionHeading(
            title: 'Popular music videos',
            onSeeAll: () => widget.onCollection('Popular music videos'),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 180),
          sliver: SliverList.builder(
            itemCount: widget.videos.length,
            itemBuilder: (context, i) {
              final video = widget.videos[i];
              return _TrackRow(
                index: i,
                video: video,
                onTap: () => widget.onPlay(
                  video,
                  queue: widget.videos,
                  queueTitle: 'Popular music videos',
                ),
                onMore: () => widget.onMore(video),
              );
            },
          ),
        ),
      ],
    ],
  );
}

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
                    InkWell(
                      onTap: widget.onProfile,
                      borderRadius: BorderRadius.circular(20),
                      child: AnimatedBuilder(
                        animation: AuthService.instance,
                        builder: (context, _) {
                          final user = AuthService.instance.currentUser;
                          return CircleAvatar(
                            radius: 17,
                            backgroundColor: user != null
                                ? green
                                : const Color(0xff444444),
                            child: user != null
                                ? Text(
                                    user.initials,
                                    style: const TextStyle(
                                      color: black,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  )
                                : const Icon(Icons.person, size: 19),
                          );
                        },
                      ),
                    ),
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
                  color: surface,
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
                      color: muted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: muted,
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
                              color: muted,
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
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          if (grid)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 5, 16, 180),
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
                    return _LikedSongsCard(
                      count: favoriteItems.length,
                      onTap: () => widget.onCollection('Liked Songs'),
                    );
                  }
                  if (loadingLibrary) {
                    return const _CardSkeleton();
                  }
                  final plIndex = i - likedOffset;
                  if (plIndex < userPlaylists.length) {
                    final pl = userPlaylists[plIndex];
                    return _CoverCard(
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
                  return _CoverCard(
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
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 180),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    if (showLiked && i == 0) {
                      return _LibraryRow(
                        title: 'Liked Songs',
                        subtitle: '${favoriteItems.length} liked songs',
                        icon: Icons.favorite,
                        color: const Color(0xff5364d6),
                        onTap: () => widget.onCollection('Liked Songs'),
                      );
                    }
                    if (loadingLibrary) {
                      return const _TrackSkeletonRow();
                    }
                    if (userPlaylists.isEmpty && likedPlaylists.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          q.isEmpty
                              ? 'Tap + to create a playlist, or heart any playlist to save it here.'
                              : 'No matching playlists found.',
                          style: const TextStyle(color: muted),
                        ),
                      );
                    }
                    final plIndex = i - likedOffset;
                    if (plIndex < userPlaylists.length) {
                      final pl = userPlaylists[plIndex];
                      return _LibraryRow(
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
                    return _LibraryRow(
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

typedef AlbumPageLoader =
    Future<
      ({
        String? title,
        String? subtitle,
        String? coverVideoId,
        List<Video> tracks,
        String? nextPageToken,
      })
    >
    Function(String? pageToken);

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({
    super.key,
    required this.title,
    this.subtitle,
    required this.videos,
    this.coverVideoId,
    this.coverUrl,
    this.album,
    this.userPlaylist,
    this.initialNextPageToken,
    this.onLoadPage,
    required this.onPlay,
    required this.onMore,
    this.onMoreInPlaylist,
    this.onSelectTab,
  });
  final String title;
  final String? subtitle;
  final List<Video> videos;
  final String? coverVideoId;
  final String? coverUrl;
  final MusicAlbum? album;
  final UserPlaylist? userPlaylist;
  final String? initialNextPageToken;
  final AlbumPageLoader? onLoadPage;
  final void Function(Video video, {List<Video>? queue, String? queueTitle})
  onPlay;
  final ValueChanged<Video> onMore;
  final void Function(Video video, UserPlaylist playlist)? onMoreInPlaylist;
  final ValueChanged<int>? onSelectTab;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  static const double _findBarHeight = 52.0;
  final _scrollController = ScrollController();
  final _findController = TextEditingController();
  final _findFocus = FocusNode();
  String _findQuery = '';
  String _sortMode = 'default';
  bool _findBarOpen = false;
  late String _title;
  late String? _subtitle;
  late String? _coverVideoId;
  late List<Video> _videos;
  String? _nextPageToken;
  bool _initialLoading = false;
  bool _loadingMore = false;
  String? _loadError;

  Color _bgColor = const Color(0xff354044);
  String? _lastColorUrl;

  void _ensureBgColor(String? artworkUrl) {
    if (_title == 'Liked Songs') {
      _bgColor = const Color(0xff4527a0);
      return;
    }
    if (artworkUrl == null ||
        artworkUrl.isEmpty ||
        _lastColorUrl == artworkUrl) {
      return;
    }
    _lastColorUrl = artworkUrl;
    final cached = ArtworkColorService.instance.cached(artworkUrl);
    if (cached != null) {
      _bgColor = cached;
      return;
    }
    ArtworkColorService.instance
        .getDominantColor(artworkUrl, fallback: const Color(0xff354044))
        .then((color) {
          if (mounted && _lastColorUrl == artworkUrl && _bgColor != color) {
            setState(() => _bgColor = color);
          }
        });
  }

  bool _poppedOnDelete = false;

  void _handleUserPlaylistChange() {
    if (_poppedOnDelete || !mounted || widget.userPlaylist == null) return;
    if (UserPlaylistsService.instance.byId(widget.userPlaylist!.id) == null) {
      _poppedOnDelete = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _title = widget.title;
    _subtitle = widget.subtitle;
    _coverVideoId = widget.coverVideoId;
    _videos = List<Video>.from(widget.videos);
    _nextPageToken = widget.initialNextPageToken;
    _scrollController.addListener(_onScroll);
    if (widget.userPlaylist != null) {
      UserPlaylistsService.instance.addListener(_handleUserPlaylistChange);
    }
    if (_title == 'Liked Songs' && _videos.isNotEmpty) {
      AvailabilityService.instance.checkVideos(_videos.map((v) => v.id));
    }
    if (_videos.isEmpty && widget.onLoadPage != null) {
      _fetchPage(null, isInitial: true);
    }
  }

  @override
  void dispose() {
    if (widget.userPlaylist != null) {
      UserPlaylistsService.instance.removeListener(_handleUserPlaylistChange);
    }
    _findController.dispose();
    _findFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<Video> get _visibleVideos {
    var list = _videos;
    if (_findQuery.isNotEmpty) {
      final q = _findQuery.toLowerCase();
      list = list
          .where(
            (v) =>
                v.title.toLowerCase().contains(q) ||
                v.artist.toLowerCase().contains(q),
          )
          .toList();
    } else {
      list = List<Video>.from(list);
    }
    if (_sortMode == 'title') {
      list.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    } else if (_sortMode == 'artist') {
      list.sort(
        (a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
      );
    }
    return list;
  }

  Future<void> _showSortSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Sort by',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            for (final option in const [
              ('default', 'Custom order'),
              ('title', 'Title (A–Z)'),
              ('artist', 'Artist (A–Z)'),
            ])
              ListTile(
                title: Text(
                  option.$2,
                  style: TextStyle(
                    fontWeight: _sortMode == option.$1
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: _sortMode == option.$1 ? green : Colors.white,
                  ),
                ),
                trailing: _sortMode == option.$1
                    ? const Icon(Icons.check, color: green)
                    : null,
                onTap: () {
                  setState(() => _sortMode = option.$1);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    if (offset <= -_findBarHeight && !_findBarOpen) {
      setState(() => _findBarOpen = true);
    } else if (offset >= _findBarHeight &&
        _findBarOpen &&
        _findQuery.isEmpty &&
        !_findFocus.hasFocus) {
      setState(() => _findBarOpen = false);
    }
    if (_loadingMore ||
        _initialLoading ||
        _nextPageToken == null ||
        widget.onLoadPage == null) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 320) {
      _fetchPage(_nextPageToken, isInitial: false);
    }
  }

  bool _handleScrollEnd(ScrollEndNotification notification) {
    if (!_scrollController.hasClients || _findBarOpen) return false;
    if (_scrollController.offset <= -(_findBarHeight * 0.5)) {
      setState(() => _findBarOpen = true);
    }
    return false;
  }

  Future<void> _fetchPage(String? pageToken, {required bool isInitial}) async {
    setState(() {
      if (isInitial) {
        _initialLoading = true;
      } else {
        _loadingMore = true;
      }
      _loadError = null;
    });
    try {
      final result = await widget.onLoadPage!(pageToken);
      if (!mounted) return;
      setState(() {
        if (result.title != null && result.title!.isNotEmpty) {
          _title = result.title!;
        }
        if (result.subtitle != null) {
          _subtitle = result.subtitle;
        }
        if (result.coverVideoId != null) {
          _coverVideoId = result.coverVideoId;
        }
        if (isInitial) {
          _videos = result.tracks;
        } else {
          _videos = [..._videos, ...result.tracks];
        }
        _nextPageToken = result.nextPageToken;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _initialLoading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _showCollectionOptionsSheet(
    BuildContext context,
    MusicAlbum? currentAlbum,
  ) {
    final showLike = currentAlbum != null && _title != 'Liked Songs';
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: AnimatedBuilder(
            animation: AuthService.instance,
            builder: (ctx, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.play_arrow),
                  title: Text(
                    'Play $_title',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: _videos.isEmpty
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          widget.onPlay(
                            _videos.first,
                            queue: _videos,
                            queueTitle: _title,
                          );
                        },
                ),
                ListTile(
                  leading: const Icon(Icons.shuffle),
                  title: const Text('Shuffle play'),
                  onTap: _videos.isEmpty
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          final shuffled = List<Video>.from(_videos)..shuffle();
                          widget.onPlay(
                            shuffled.first,
                            queue: shuffled,
                            queueTitle: _title,
                          );
                        },
                ),
                ListTile(
                  enabled:
                      AuthService.instance.isAuthenticated &&
                      _videos.isNotEmpty,
                  leading: const Icon(Icons.meeting_room_outlined),
                  title: const Text('Start in a room'),
                  subtitle: !AuthService.instance.isAuthenticated
                      ? const Text(
                          'Log in to start a room',
                          style: TextStyle(color: muted, fontSize: 12),
                        )
                      : null,
                  onTap:
                      !AuthService.instance.isAuthenticated || _videos.isEmpty
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          startListeningRoom(
                            context,
                            title: _title,
                            tracks: _videos,
                          );
                        },
                ),
                if (showLike)
                  AnimatedBuilder(
                    animation: LikedPlaylistsService.instance,
                    builder: (ctx, _) {
                      final isLiked = LikedPlaylistsService.instance.isLiked(
                        currentAlbum.playlistId,
                      );
                      return ListTile(
                        leading: Icon(
                          isLiked ? Icons.favorite : Icons.favorite_border,
                          color: isLiked ? green : null,
                        ),
                        title: Text(
                          isLiked
                              ? 'Remove from Your Library'
                              : 'Add to Your Library',
                        ),
                        onTap: () {
                          LikedPlaylistsService.instance.toggle(currentAlbum);
                          Navigator.pop(ctx);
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        UserPlaylistsService.instance,
        FavoritesService.instance,
      ]),
      builder: (context, _) {
        final liveUserPlaylist = widget.userPlaylist != null
            ? UserPlaylistsService.instance.byId(widget.userPlaylist!.id)
            : null;
        if (liveUserPlaylist != null) {
          _title = liveUserPlaylist.name;
          _videos = liveUserPlaylist.tracks;
          _coverVideoId = liveUserPlaylist.coverVideoId;
          _subtitle =
              '${liveUserPlaylist.isPublic ? 'Public' : 'Private'} • ${liveUserPlaylist.tracks.length} ${liveUserPlaylist.tracks.length == 1 ? 'song' : 'songs'}';
        } else if (_title == 'Liked Songs') {
          _videos = FavoritesService.instance.items;
          _coverVideoId = _videos.isNotEmpty ? _videos.first.id : null;
        }
        final visibleVideos = _visibleVideos;
        final skeletonCount = _initialLoading ? 8 : (_loadingMore ? 4 : 0);
        final currentAlbum = widget.album != null
            ? MusicAlbum(
                playlistId: widget.album!.playlistId,
                title: _title,
                artist: widget.album!.artist,
                coverVideoId: _coverVideoId ?? widget.album!.coverVideoId,
                coverUrl: widget.coverUrl,
              )
            : null;
        final showPlaylistLike =
            currentAlbum != null && _title != 'Liked Songs';
        final effectiveCoverUrl =
            widget.coverUrl ??
            (_coverVideoId != null
                ? 'https://i.ytimg.com/vi/$_coverVideoId/mqdefault.jpg'
                : null);
        _ensureBgColor(effectiveCoverUrl);
        return Scaffold(
          backgroundColor: black,
          extendBody: true,
          body: Stack(
            children: [
              AnimatedBuilder(
                animation: _scrollController,
                builder: (context, _) {
                  final offset = _scrollController.hasClients
                      ? _scrollController.offset
                      : 0.0;
                  final baseHeight = MediaQuery.sizeOf(context).height * 0.52;
                  final top = offset < 0 ? 0.0 : -offset;
                  final height = offset < 0 ? baseHeight - offset : baseHeight;
                  return Positioned(
                    top: top,
                    left: 0,
                    right: 0,
                    height: height,
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOut,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [_bgColor, black],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              SafeArea(
                bottom: false,
                child: NotificationListener<ScrollEndNotification>(
                  onNotification: _handleScrollEnd,
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.pop(context),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                alignment: Alignment.centerLeft,
                                icon: const Icon(Icons.arrow_back),
                              ),
                              const Spacer(),
                              IconButton(
                                onPressed: () {
                                  if (liveUserPlaylist != null) {
                                    showPlaylistSettingsSheet(
                                      context,
                                      liveUserPlaylist,
                                    );
                                  } else {
                                    _showCollectionOptionsSheet(
                                      context,
                                      currentAlbum,
                                    );
                                  }
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                alignment: Alignment.centerRight,
                                icon: const Icon(Icons.more_horiz),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: AnimatedBuilder(
                          animation: Listenable.merge([
                            _scrollController,
                            _findFocus,
                          ]),
                          builder: (context, child) {
                            final offset = _scrollController.hasClients
                                ? _scrollController.offset
                                : 0.0;
                            final alwaysOpen =
                                _findQuery.isNotEmpty || _findFocus.hasFocus;
                            final double factor;
                            if (alwaysOpen) {
                              factor = 1.0;
                            } else if (_findBarOpen) {
                              factor = offset <= 0
                                  ? 1.0
                                  : (1.0 - (offset / _findBarHeight)).clamp(
                                      0.0,
                                      1.0,
                                    );
                            } else {
                              factor = offset < 0
                                  ? (-offset / _findBarHeight).clamp(0.0, 1.0)
                                  : 0.0;
                            }
                            if (factor == 0.0) {
                              return const SizedBox.shrink();
                            }
                            return ClipRect(
                              child: Align(
                                alignment: Alignment.topCenter,
                                heightFactor: factor,
                                child: Opacity(opacity: factor, child: child),
                              ),
                            );
                          },
                          child: SizedBox(
                            height: _findBarHeight,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: TextField(
                                        controller: _findController,
                                        focusNode: _findFocus,
                                        onChanged: (v) => setState(
                                          () => _findQuery = v.trim(),
                                        ),
                                        textAlignVertical:
                                            TextAlignVertical.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'Find in playlist',
                                          hintStyle: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.78,
                                            ),
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          prefixIcon: const Icon(
                                            Icons.search,
                                            size: 19,
                                            color: Colors.white,
                                          ),
                                          suffixIcon: _findQuery.isNotEmpty
                                              ? IconButton(
                                                  onPressed: () {
                                                    _findController.clear();
                                                    setState(
                                                      () => _findQuery = '',
                                                    );
                                                  },
                                                  icon: const Icon(
                                                    Icons.close,
                                                    size: 18,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : null,
                                          border: InputBorder.none,
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Material(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                    child: InkWell(
                                      onTap: _showSortSheet,
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        height: 38,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          'Sort',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: _sortMode != 'default'
                                                ? green
                                                : Colors.white,
                                          ),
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
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: _AlbumArt(
                                  video: _coverVideoId != null
                                      ? Video(
                                          id: _coverVideoId!,
                                          title: _title,
                                          artist: '',
                                        )
                                      : (_videos.isEmpty
                                            ? null
                                            : _videos.first),
                                  imageUrl: widget.coverUrl,
                                  size: 220,
                                  radius: 4,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                _title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -.4,
                                ),
                              ),
                              if (liveUserPlaylist != null &&
                                  liveUserPlaylist.isPublic) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundColor: green,
                                      child: Text(
                                        AuthService
                                                .instance
                                                .currentUser
                                                ?.initials ??
                                            'U',
                                        style: const TextStyle(
                                          color: Colors.black,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AuthService.instance.currentUser?.name ??
                                          'User',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 8),
                              if (liveUserPlaylist != null)
                                Row(
                                  children: [
                                    Icon(
                                      liveUserPlaylist.isPublic
                                          ? Icons.public
                                          : Icons.lock_outline,
                                      size: 14,
                                      color: muted,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _subtitle ?? '',
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  _subtitle ?? 'A collection of music videos picked for you.',
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  if (showPlaylistLike)
                                    AnimatedBuilder(
                                      animation: LikedPlaylistsService.instance,
                                      builder: (context, _) {
                                        final isLiked = LikedPlaylistsService
                                            .instance
                                            .isLiked(currentAlbum.playlistId);
                                        return IconButton(
                                          onPressed: () => LikedPlaylistsService
                                              .instance
                                              .toggle(currentAlbum),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 36,
                                            minHeight: 36,
                                          ),
                                          alignment: Alignment.centerLeft,
                                          icon: Icon(
                                            isLiked
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            color: isLiked ? green : muted,
                                          ),
                                        );
                                      },
                                    ),
                                  IconButton(
                                    onPressed: () {},
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    alignment: showPlaylistLike
                                        ? Alignment.center
                                        : Alignment.centerLeft,
                                    icon: const Icon(
                                      Icons.share_outlined,
                                      color: muted,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    onPressed: _videos.isEmpty
                                        ? null
                                        : () {
                                            final shuffled = List<Video>.from(
                                              _videos,
                                            )..shuffle();
                                            widget.onPlay(
                                              shuffled.first,
                                              queue: shuffled,
                                              queueTitle: _title,
                                            );
                                          },
                                    icon: Icon(
                                      Icons.shuffle,
                                      color: _videos.isEmpty
                                          ? muted.withValues(alpha: 0.4)
                                          : muted,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton.filled(
                                    onPressed: _videos.isEmpty
                                        ? null
                                        : () => widget.onPlay(
                                            _videos.first,
                                            queue: _videos,
                                            queueTitle: _title,
                                          ),
                                    style: IconButton.styleFrom(
                                      backgroundColor: green,
                                      foregroundColor: black,
                                      fixedSize: const Size(52, 52),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: const Icon(
                                      Icons.play_arrow,
                                      size: 30,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_loadError != null)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _loadError!,
                                    style: const TextStyle(
                                      color: Colors.orangeAccent,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                if (widget.onLoadPage != null)
                                  TextButton(
                                    onPressed: () => _fetchPage(
                                      _videos.isEmpty ? null : _nextPageToken,
                                      isInitial: _videos.isEmpty,
                                    ),
                                    child: const Text('Retry'),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (_findQuery.isNotEmpty && visibleVideos.isEmpty)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(28),
                            child: Center(
                              child: Text(
                                'No matching songs in this playlist',
                                style: TextStyle(color: muted, fontSize: 13.5),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            if (index < visibleVideos.length) {
                              final video = visibleVideos[index];
                              return AnimatedBuilder(
                                animation: AvailabilityService.instance,
                                builder: (context, _) {
                                  final unavailable = AvailabilityService
                                      .instance
                                      .isVideoUnavailable(video.id);
                                  return _TrackRow(
                                    index: index,
                                    video: video,
                                    showLike: _title != 'Liked Songs',
                                    isUnavailable: unavailable,
                                    onTap: () {
                                      if (unavailable) {
                                        ScaffoldMessenger.of(context)
                                          ..hideCurrentSnackBar()
                                          ..showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'YouTube probably removed "${video.title}" or made it unavailable.',
                                              ),
                                            ),
                                          );
                                        return;
                                      }
                                      widget.onPlay(
                                        video,
                                        queue: visibleVideos,
                                        queueTitle: _title,
                                      );
                                    },
                                    onMore: () {
                                      if (liveUserPlaylist != null &&
                                          widget.onMoreInPlaylist != null) {
                                        widget.onMoreInPlaylist!(
                                          video,
                                          liveUserPlaylist,
                                        );
                                      } else {
                                        widget.onMore(video);
                                      }
                                    },
                                  );
                                },
                              );
                            }
                            return const _TrackSkeletonRow();
                          }, childCount: visibleVideos.length + skeletonCount),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 180)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: black,
    appBar: AppBar(
      backgroundColor: black,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      title: const Text(
        'Settings',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
    bottomNavigationBar: const _MiniPlayer(),
    body: AnimatedBuilder(
      animation: Listenable.merge([
        UpdateService.instance,
        AppSettingsService.instance,
      ]),
      builder: (context, _) {
        final update = UpdateService.instance.availableUpdate;
        final swipeDir = AppSettingsService.instance.swipeDirection;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              leading: const Icon(
                Icons.person_outline,
                color: Colors.white,
                size: 26,
              ),
              title: const Text(
                'Account',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Your profile · View your Youtify profile',
                style: TextStyle(color: muted, fontSize: 12.5),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => UserProfileScreen(
                    likedCount: FavoritesService.instance.ids.length,
                    recentCount:
                        AuthService.instance.currentUser?.playedCount ?? 0,
                    onOpenSettings: () => Navigator.pop(context),
                    onOpenTaste: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const TasteSetupScreen(),
                      ),
                    ),
                    bottomMiniPlayer: const _MiniPlayer(),
                  ),
                ),
              ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              leading: const Icon(
                Icons.swipe_outlined,
                color: Colors.white,
                size: 26,
              ),
              title: const Text(
                'General',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Swipe to add to queue',
                style: TextStyle(color: muted, fontSize: 12.5),
              ),
              trailing: DropdownButtonHideUnderline(
                child: DropdownButton<SwipeQueueDirection>(
                  value: swipeDir,
                  dropdownColor: const Color(0xff282828),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  items: SwipeQueueDirection.values
                      .map(
                        (d) => DropdownMenuItem(value: d, child: Text(d.label)),
                      )
                      .toList(),
                  onChanged: (next) {
                    if (next != null) {
                      AppSettingsService.instance.setSwipeDirection(next);
                    }
                  },
                ),
              ),
            ),
            if (update != null)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                leading: const Icon(
                  Icons.system_update_outlined,
                  color: green,
                  size: 26,
                ),
                title: const Text(
                  'App update',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: green,
                  ),
                ),
                subtitle: Text(
                  'Update available · ${update.displayTag}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 12.5),
                ),
                onTap: () => showAppUpdateDialog(context, update),
              ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              leading: const Icon(
                Icons.feedback_outlined,
                color: Colors.white,
                size: 26,
              ),
              title: const Text(
                'Send Feedback',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Report a bug or suggest a feature',
                style: TextStyle(color: muted, fontSize: 12.5),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const FeedbackScreen()),
              ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              leading: const Icon(
                Icons.info_outline,
                color: Colors.white,
                size: 26,
              ),
              title: const Text(
                'About',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                UpdateService.instance.isChecking
                    ? 'Version ${UpdateService.displayVersion} · Checking for updates...'
                    : 'Version ${UpdateService.displayVersion} · Check for updates',
                style: const TextStyle(color: muted, fontSize: 12.5),
              ),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final found = await UpdateService.instance.checkForUpdate(
                  force: true,
                );
                if (!context.mounted) return;
                if (found == null) {
                  messenger
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          'You are on the latest version (${UpdateService.displayVersion})',
                        ),
                      ),
                    );
                } else {
                  await showAppUpdateDialog(context, found);
                }
              },
            ),
          ],
        );
      },
    ),
  );
}

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController = TextEditingController(
    text: AuthService.instance.currentUser?.email ?? '',
  );
  final TextEditingController _messageController = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final msg = await AuthService.instance.sendFeedback(
        email: _emailController.text,
        message: _messageController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
      Navigator.pop(context);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not send feedback. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: black,
    appBar: AppBar(
      backgroundColor: surface,
      title: const Text(
        'Send Feedback',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Tell us what you think or report an issue.',
                style: TextStyle(color: muted, fontSize: 13.5),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Email ID',
                  labelStyle: const TextStyle(color: muted),
                  filled: true,
                  fillColor: surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
                validator: (value) {
                  final v = value?.trim() ?? '';
                  if (v.isEmpty || !v.contains('@') || !v.contains('.')) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _messageController,
                maxLines: 5,
                maxLength: 2000,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Message',
                  alignLabelWithHint: true,
                  labelStyle: const TextStyle(color: muted),
                  filled: true,
                  fillColor: surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
                validator: (value) {
                  final v = value?.trim() ?? '';
                  if (v.length < 3) {
                    return 'Please enter at least 3 characters';
                  }
                  return null;
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: Colors.orangeAccent,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _sending ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                ),
                child: _sending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: black,
                        ),
                      )
                    : const Text(
                        'Send Feedback',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class TasteSetupScreen extends StatefulWidget {
  const TasteSetupScreen({super.key, this.finishToHome = false});
  final bool finishToHome;
  @override
  State<TasteSetupScreen> createState() => _TasteSetupScreenState();
}

class _TasteSetupScreenState extends State<TasteSetupScreen> {
  int step = 0;
  final selected = <String>{};
  static const artists = [
    'Taylor Swift',
    'The Weeknd',
    'Drake',
    'Billie Eilish',
    'Ed Sheeran',
    'Ariana Grande',
    'Kendrick Lamar',
    'Dua Lipa',
    'Coldplay',
    'Adele',
    'Arijit Singh',
    'Bad Bunny',
  ];
  static const podcasts = [
    'Music stories',
    'Comedy',
    'News',
    'Culture',
    'Technology',
    'True crime',
    'Wellness',
    'Sports',
  ];
  static const palette = [
    Color(0xff34545c),
    Color(0xff49365f),
    Color(0xff73434c),
    Color(0xff32583f),
    Color(0xff60502f),
    Color(0xff3c4a6a),
  ];
  @override
  Widget build(BuildContext context) {
    final choices = step == 0 ? artists : podcasts;
    return Scaffold(
      backgroundColor: black,
      appBar: AppBar(
        backgroundColor: black,
        leading: IconButton(
          onPressed: () =>
              step == 0 ? Navigator.pop(context) : setState(() => step = 0),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          step == 0 ? 'Choose artists' : 'Choose podcasts',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Text(
              step == 0
                  ? 'Pick a few artists you love. We’ll use them to shape your music picks.'
                  : 'Choose a few topics and we’ll find podcasts you might enjoy.',
              style: const TextStyle(color: muted, height: 1.5),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: choices.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.2,
              ),
              itemBuilder: (context, i) {
                final label = choices[i];
                final isSelected = selected.contains(label);
                final color = palette[i % palette.length];
                return InkWell(
                  onTap: () => setState(
                    () => isSelected
                        ? selected.remove(label)
                        : selected.add(label),
                  ),
                  borderRadius: BorderRadius.circular(7),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [color, const Color(0xff171717)],
                          ),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        alignment: Alignment.bottomLeft,
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 9,
                        top: 9,
                        child: Icon(
                          isSelected
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          color: isSelected ? green : Colors.white70,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
            child: FilledButton(
              onPressed: () {
                if (step == 0) {
                  setState(() => step = 1);
                } else if (widget.finishToHome) {
                  Navigator.popUntil(context, (route) => route.isFirst);
                } else {
                  Navigator.pop(context);
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: green,
                foregroundColor: black,
                minimumSize: const Size(140, 48),
              ),
              child: Text(
                step == 0 ? 'Continue' : 'Done',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer();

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
                                      color: isLiked ? green : Colors.white70,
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
                          player.isLoading ? green : Colors.white,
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

class _CollapsedRoomBar extends StatelessWidget {
  const _CollapsedRoomBar();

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
                        color: green,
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
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: room.members[i].isOwner
                            ? green
                            : const Color(0xff222222),
                        child: Text(
                          room.members[i].name.isNotEmpty
                              ? room.members[i].name[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: room.members[i].isOwner
                                ? black
                                : Colors.white,
                          ),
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
  );
}

class _AppBottomBar extends StatelessWidget {
  const _AppBottomBar({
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
        const _CollapsedRoomBar(),
        const _MiniPlayer(),
        if (showNav)
          NavigationBarTheme(
            data: NavigationBarThemeData(
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final isSelected = states.contains(WidgetState.selected);
                return TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.white : muted,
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
                  icon: Icon(Icons.home_outlined, color: muted),
                  selectedIcon: Icon(Icons.home_filled, color: Colors.white),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.search, color: muted),
                  selectedIcon: Icon(Icons.search, color: Colors.white),
                  label: 'Search',
                ),
                NavigationDestination(
                  icon: Icon(Icons.library_music_outlined, color: muted),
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

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.onSeeAll});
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
              color: muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _AlbumShelf extends StatelessWidget {
  const _AlbumShelf({required this.albums, required this.onTap});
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
          child: _CoverCard(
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

class _CoverCard extends StatelessWidget {
  const _CoverCard({
    required this.video,
    required this.onTap,
    this.onLongPress,
    this.subtitle,
    this.imageUrl,
    this.showLike = true,
    this.isUnavailable = false,
  });
  final Video video;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? subtitle;
  final String? imageUrl;
  final bool showLike;
  final bool isUnavailable;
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
                        child: _Thumbnail(video: video, imageUrl: imageUrl),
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
                            child: _LikeButton(video: video, size: 18),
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
              style: const TextStyle(fontSize: 11, height: 1.3, color: muted),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SearchPlaylistCard extends StatelessWidget {
  const _SearchPlaylistCard({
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
                    child: _Thumbnail(video: previewVideo, imageUrl: coverUrl),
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
              style: const TextStyle(fontSize: 11, height: 1.3, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class PlaylistSearchResultsScreen extends StatefulWidget {
  const PlaylistSearchResultsScreen({
    super.key,
    required this.query,
    required this.onCollection,
    required this.onAlbum,
    this.initialCommunityPlaylists = const [],
    this.initialAlbums = const [],
  });

  final String query;
  final List<PublicPlaylistResult> initialCommunityPlaylists;
  final List<MusicAlbum> initialAlbums;
  final void Function(
    String, {
    List<Video>? items,
    UserPlaylist? userPlaylist,
    String? subtitle,
  })
  onCollection;
  final ValueChanged<MusicAlbum> onAlbum;

  @override
  State<PlaylistSearchResultsScreen> createState() =>
      _PlaylistSearchResultsScreenState();
}

class _PlaylistSearchResultsScreenState
    extends State<PlaylistSearchResultsScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<PublicPlaylistResult> _communityPlaylists = [];
  final List<MusicAlbum> _albums = [];
  int? _nextOffset = 0;
  String? _nextPageToken;
  bool _hasMore = true;
  bool _loadingInitial = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadPage(isInitial: true);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loadingInitial || _loadingMore || !_hasMore) return;
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 320) {
      _loadPage(isInitial: false);
    }
  }

  Future<void> _loadPage({required bool isInitial}) async {
    if (!isInitial && (!_hasMore || _loadingMore)) return;
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) {
      setState(() {
        _communityPlaylists
          ..clear()
          ..addAll(widget.initialCommunityPlaylists);
        _albums
          ..clear()
          ..addAll(widget.initialAlbums);
        _hasMore = false;
        _loadingInitial = false;
      });
      return;
    }

    setState(() {
      if (isInitial) {
        _loadingInitial = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });

    try {
      final params = <String, String>{
        'q': widget.query,
        'limit': '20',
        if (!isInitial && _nextOffset != null) 'offset': '$_nextOffset',
        if (!isInitial && _nextPageToken != null && _nextPageToken!.isNotEmpty)
          'pageToken': _nextPageToken!,
      };
      final uri = Uri.parse('$base/youtube/search/playlists')
          .replace(queryParameters: params);
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('Failed to load playlists (${response.statusCode}).');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final foundCommunity = (data['communityPlaylists'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(PublicPlaylistResult.fromJson)
          .where((p) => p.id.isNotEmpty && p.tracks.isNotEmpty)
          .toList();
      final foundAlbums = (data['albums'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(MusicAlbum.fromJson)
          .where((a) => a.playlistId.isNotEmpty)
          .toList();

      if (!mounted) return;
      setState(() {
        if (isInitial) {
          _communityPlaylists.clear();
          _albums.clear();
        }
        final existingCommunityIds = _communityPlaylists
            .map((p) => p.id)
            .toSet();
        for (final pl in foundCommunity) {
          if (existingCommunityIds.add(pl.id)) {
            _communityPlaylists.add(pl);
          }
        }
        final existingAlbumIds = _albums.map((a) => a.playlistId).toSet();
        for (final album in foundAlbums) {
          if (existingAlbumIds.add(album.playlistId)) {
            _albums.add(album);
          }
        }
        _nextOffset = (data['nextOffset'] as num?)?.toInt();
        _nextPageToken = data['nextPageToken'] as String?;
        _hasMore = data['hasMore'] == true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (isInitial &&
            _communityPlaylists.isEmpty &&
            _albums.isEmpty &&
            (widget.initialCommunityPlaylists.isNotEmpty ||
                widget.initialAlbums.isNotEmpty)) {
          _communityPlaylists.addAll(widget.initialCommunityPlaylists);
          _albums.addAll(widget.initialAlbums);
          _hasMore = false;
        } else {
          _error = e.toString().replaceFirst('Exception: ', '');
        }
      });
    } finally {
      if (mounted) {
        setState(() {
          _loadingInitial = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalCount = _communityPlaylists.length + _albums.length;
    return Scaffold(
      backgroundColor: black,
      appBar: AppBar(
        backgroundColor: black,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Playlists · ${widget.query}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: _loadingInitial
          ? const Center(child: CircularProgressIndicator(color: spotifyGreen))
          : totalCount == 0
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error ?? 'No playlists found',
                  style: TextStyle(
                    color: _error != null ? Colors.orangeAccent : muted,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.72,
                        ),
                    delegate: SliverChildBuilderDelegate((context, i) {
                      if (i < _communityPlaylists.length) {
                        final pl = _communityPlaylists[i];
                        return _SearchPlaylistCard(
                          title: pl.name,
                          subtitle:
                              'By ${pl.ownerName} · ${pl.trackCount} ${pl.trackCount == 1 ? 'song' : 'songs'}',
                          coverVideoId: pl.coverVideoId,
                          coverUrl: pl.coverUrl,
                          isCommunity: true,
                          onTap: () => widget.onCollection(
                            pl.name,
                            items: pl.tracks,
                            userPlaylist: UserPlaylistsService.instance.byId(
                              pl.id,
                            ),
                            subtitle: 'Public Playlist · by ${pl.ownerName}',
                          ),
                        );
                      }
                      final album = _albums[i - _communityPlaylists.length];
                      return _SearchPlaylistCard(
                        title: album.title,
                        subtitle: 'Playlist · ${album.artist}',
                        coverVideoId: album.coverVideoId,
                        coverUrl: album.coverUrl,
                        isCommunity: false,
                        onTap: () => widget.onAlbum(album),
                      );
                    }, childCount: totalCount),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 140, top: 8),
                    child: _loadingMore
                        ? const Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: spotifyGreen,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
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
                child: _Thumbnail(video: video, imageUrl: imageUrl),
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

class _LikedQuickTile extends StatelessWidget {
  const _LikedQuickTile({required this.onTap});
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

class _AlbumArt extends StatelessWidget {
  const _AlbumArt({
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
            color: surface,
            child: Icon(Icons.music_note, size: 54),
          )
        : ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: _Thumbnail(video: video!, imageUrl: imageUrl),
          ),
  );
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.video, this.imageUrl});
  final Video video;
  final String? imageUrl;
  @override
  Widget build(BuildContext context) =>
      ProgressiveArtwork(url: imageUrl ?? video.resolvedArtworkUrl);
}

class _LikedSongsCard extends StatelessWidget {
  const _LikedSongsCard({required this.count, required this.onTap});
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
            style: const TextStyle(fontSize: 11, height: 1.3, color: muted),
          ),
        ],
      ),
    ),
  );
}

class _LibraryRow extends StatelessWidget {
  const _LibraryRow({
    required this.title,
    required this.subtitle,
    this.video,
    this.icon,
    this.color,
    this.onTap,
    this.onLongPress,
    this.isUnavailable = false,
  });
  final String title;
  final String subtitle;
  final Video? video;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isUnavailable;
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
                child: _Thumbnail(video: video!),
              ),
            )
          : Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color ?? surface,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(icon ?? Icons.music_note, color: Colors.white),
            ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 10, color: muted),
      ),
      trailing: const Icon(Icons.chevron_right, color: muted, size: 20),
    ),
  );
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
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
                      color: green,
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
            color: isCurrent ? green : null,
          ),
        ),
        subtitle: Text(
          isUnavailable ? 'Unavailable on YouTube' : video.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: muted, fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showLike) _LikeButton(video: video, size: 20),
            IconButton(
              onPressed: onMore,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
              alignment: Alignment.centerRight,
              icon: const Icon(Icons.more_vert, size: 20, color: muted),
            ),
          ],
        ),
      );

      if (isUnavailable) {
        return Opacity(opacity: 0.45, child: row);
      }

      return _SwipeToQueueTile(
        onQueue: () {
          PlayerService.instance.addToQueue(video);
          if (RoomService.instance.inRoom && RoomService.instance.isOwner) {
            RoomService.instance.ownerAddTrack(video);
          }
          ScaffoldMessenger.of(context)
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

class _SwipeToQueueTile extends StatefulWidget {
  const _SwipeToQueueTile({required this.onQueue, required this.child});
  final VoidCallback onQueue;
  final Widget child;

  @override
  State<_SwipeToQueueTile> createState() => _SwipeToQueueTileState();
}

class _SwipeToQueueTileState extends State<_SwipeToQueueTile>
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
        final allowRight =
            dir == SwipeQueueDirection.right || dir == SwipeQueueDirection.both;
        final allowLeft =
            dir == SwipeQueueDirection.left || dir == SwipeQueueDirection.both;
        final minDrag = allowLeft ? -maxDrag : 0.0;
        final maxAllowedDrag = allowRight ? maxDrag : 0.0;
        final reached = _dragX.abs() >= triggerThreshold;
        final swipingRight = _dragX > 0;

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
              widget.onQueue();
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
                    color: reached ? green : const Color(0xff188c44),
                    alignment: swipingRight
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: swipingRight
                          ? [
                              Icon(
                                reached
                                    ? Icons.playlist_add_check
                                    : Icons.queue_music,
                                color: black,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                reached ? 'Release to queue' : 'Add to queue',
                                style: const TextStyle(
                                  color: black,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ]
                          : [
                              Text(
                                reached ? 'Release to queue' : 'Add to queue',
                                style: const TextStyle(
                                  color: black,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                reached
                                    ? Icons.playlist_add_check
                                    : Icons.queue_music,
                                color: black,
                              ),
                            ],
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(_dragX, 0),
                child: _dragX != 0
                    ? ColoredBox(color: black, child: widget.child)
                    : widget.child,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton({required this.video, this.size = 22});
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
          color: isLiked ? green : muted,
          size: size,
        ),
      );
    },
  );
}

class _SkeletonBox extends StatefulWidget {
  const _SkeletonBox({this.width, required this.height, this.radius = 4});
  final double? width;
  final double height;
  final double radius;

  @override
  State<_SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<_SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Color.lerp(
          const Color(0xff222222),
          const Color(0xff333333),
          _controller.value,
        ),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    ),
  );
}

class _TrackSkeletonRow extends StatelessWidget {
  const _TrackSkeletonRow();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      children: [
        _SkeletonBox(width: 18, height: 12),
        SizedBox(width: 12),
        _SkeletonBox(width: 48, height: 48, radius: 4),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SkeletonBox(width: 170, height: 13),
              SizedBox(height: 8),
              _SkeletonBox(width: 110, height: 10),
            ],
          ),
        ),
        SizedBox(width: 12),
        _SkeletonBox(width: 16, height: 16, radius: 8),
      ],
    ),
  );
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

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
              child: _SkeletonBox(height: double.infinity, radius: 6),
            ),
          ),
        ),
        SizedBox(height: 8),
        _SkeletonBox(width: 110, height: 12),
        SizedBox(height: 6),
        _SkeletonBox(width: 75, height: 10),
      ],
    ),
  );
}

class _QuickTileSkeleton extends StatelessWidget {
  const _QuickTileSkeleton();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(5),
    child: Container(
      color: const Color(0xff282828),
      child: const Row(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: _SkeletonBox(height: double.infinity, radius: 0),
          ),
          SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: 12),
              child: _SkeletonBox(height: 11),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ShelfSkeleton extends StatelessWidget {
  const _ShelfSkeleton();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 229,
    child: ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      scrollDirection: Axis.horizontal,
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, _) => const SizedBox(width: 150, child: _CardSkeleton()),
    ),
  );
}
