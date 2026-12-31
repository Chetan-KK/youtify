import 'dart:convert';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'data/demo_catalog.dart';
import 'models/media_models.dart';
import 'screens/collection_screen.dart';
import 'screens/friends_screen.dart';
import 'screens/home_tab.dart';
import 'screens/library_tab.dart';
import 'screens/player_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/room_screen.dart';
import 'screens/search_tab.dart';
import 'screens/settings_screen.dart';
import 'screens/taste_setup_screen.dart';
import 'services/app_settings_service.dart';
import 'services/auth_service.dart';
import 'services/availability_service.dart';
import 'services/desktop_browser_player.dart';
import 'services/favorites_service.dart';
import 'services/liked_playlists_service.dart';
import 'services/player_service.dart';
import 'services/push_notification_service.dart';
import 'services/recent_searches_service.dart';
import 'services/room_service.dart';
import 'services/update_service.dart';
import 'services/user_playlists_service.dart';
import 'widgets/app_bottom_bar.dart';
import 'widgets/desktop_shell.dart';
import 'widgets/playlist_sheets.dart';
import 'widgets/spotify_ui.dart';
import 'widgets/update_dialog.dart';

const green = Color(0xff1ed760);
const black = Color(0xff121212);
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

class _YoutifyShellState extends State<YoutifyShell>
    with WidgetsBindingObserver {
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

  static const _shareChannel = MethodChannel('youtify/share');

  Set<String> get liked => FavoritesService.instance.ids;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkForAppUpdate();
    RoomService.instance.addListener(_onGlobalRoomChange);
    _shareChannel.setMethodCallHandler(_handleShareMethod);
    _checkInitialSharedText();
    PushNotificationService.instance.init(onRoomInvite: _handleRoomInvite);
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      _exitListener = AppLifecycleListener(
        onExitRequested: () async {
          await DesktopBrowserPlayer.instance.dispose();
          return AppExitResponse.exit;
        },
      );
    }
  }

  AppLifecycleListener? _exitListener;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      if (RoomService.instance.inRoom) {
        RoomService.instance.leaveRoom();
      }
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.linux ||
              defaultTargetPlatform == TargetPlatform.windows ||
              defaultTargetPlatform == TargetPlatform.macOS)) {
        DesktopBrowserPlayer.instance.dispose();
      }
    }
  }

  bool _inviteSheetOpen = false;

  Future<void> _handleRoomInvite(
    RoomInvitePayload invite, {
    required bool openedFromTap,
  }) async {
    if (!mounted) return;
    if (RoomService.instance.room?.code == invite.roomCode) {
      if (openedFromTap) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('You are already in this room.')),
          );
        showRoomSheet(context);
      }
      return;
    }
    if (openedFromTap) {
      await _joinInvitedRoom(invite.roomCode);
      return;
    }
    if (_inviteSheetOpen) return;
    _inviteSheetOpen = true;
    var joined = false;
    try {
      joined = await showIncomingRoomInviteSheet(
        context,
        senderName: invite.senderName,
        roomTitle: invite.roomTitle,
        roomCode: invite.roomCode,
        onJoin: () => _joinInvitedRoom(invite.roomCode, openRoomSheet: false),
      );
    } finally {
      _inviteSheetOpen = false;
    }
    if (joined && mounted) {
      showRoomSheet(context);
    }
  }

  Future<bool> _joinInvitedRoom(
    String code, {
    bool openRoomSheet = true,
  }) async {
    final normalized = code.trim().toUpperCase();
    if (RoomService.instance.room?.code == normalized) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('You are already in this room.')),
        );
      if (openRoomSheet) showRoomSheet(context);
      return true;
    }
    try {
      await RoomService.instance.joinRoom(normalized);
      if (!mounted) return false;
      if (openRoomSheet) showRoomSheet(context);
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('RoomException: ', ''))),
        );
      return false;
    }
  }

  Future<void> _handleShareMethod(MethodCall call) async {
    if (call.method == 'onSharedText') {
      _handleSharedText(call.arguments as String?);
    }
  }

  Future<void> _checkInitialSharedText() async {
    try {
      final text = await _shareChannel.invokeMethod<String>(
        'getInitialSharedText',
      );
      if (text != null && text.trim().isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _handleSharedText(text);
        });
      }
    } catch (_) {}
  }

  Future<void> _handleSharedText(String? raw) async {
    if (!mounted || raw == null || raw.trim().isEmpty) return;
    final match = RegExp(
      r'(https?://(?:open\.spotify\.com/(?:intl-[a-z-]+/)?(?:playlist|album|artist)/[A-Za-z0-9]+|spotify\.link/[A-Za-z0-9]+|spotify\.app\.link/[A-Za-z0-9]+|spoti\.fi/[A-Za-z0-9]+)[^\s]*|spotify:(?:playlist|album|artist):[A-Za-z0-9]+)',
      caseSensitive: false,
    ).firstMatch(raw);
    if (match == null) return;
    final playlistUrl = match.group(0)!;
    final imported = await showImportSpotifyPlaylistSheet(
      context,
      initialUrl: playlistUrl,
      showPreview: true,
    );
    if (imported != null && mounted) {
      setState(() => tab = 2);
      openCollection(
        imported.name,
        items: imported.tracks,
        userPlaylist: imported,
      );
    }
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
    RecentSearchesService.instance.addQuery(search);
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
    final isSearchPlay =
        queueTitle != null &&
        (queueTitle.startsWith('Search: ') || queueTitle == 'Recents');
    final initialQueue = isSearchPlay ? [video] : queue;
    if (RoomService.instance.inRoom) {
      if (RoomService.instance.isOwner) {
        final wasSmartShuffle = PlayerService.instance.isSmartShuffle;
        if (wasSmartShuffle) {
          PlayerService.instance.resetSmartShuffleToOff();
        }
        setState(() {
          activeVideo = video;
          recent.removeWhere((item) => item.id == video.id);
          recent.insert(0, video);
        });
        RoomService.instance.ownerPlayExternal(
          video,
          queue: initialQueue,
          title: queueTitle,
        );
        if (isSearchPlay || wasSmartShuffle) {
          _loadSearchRecommendations(video);
        }
        if (MediaQuery.sizeOf(context).width < 900) {
          Navigator.of(context).push(PlayerScreen.route());
        }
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
      queue: initialQueue,
      queueTitle: queueTitle,
    );
    if (isSearchPlay) {
      _loadSearchRecommendations(video);
    }
    if (MediaQuery.sizeOf(context).width < 900) {
      Navigator.of(context).push(PlayerScreen.route());
    }
  }

  Future<void> _loadSearchRecommendations(Video seed) async {
    final items = await PlayerService.instance.fetchRelatedTracks(seed.id);
    if (!mounted || items.isEmpty) return;

    if (RoomService.instance.inRoom && RoomService.instance.isOwner) {
      await RoomService.instance.ownerAppendRecommendations(seed.id, items);
    } else if (!RoomService.instance.inRoom) {
      PlayerService.instance.appendUnqueuedRecommendations(seed.id, items);
    }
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
                              content: Text(
                                'Added "${video.title}" to room queue',
                              ),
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
                              content: Text(
                                'Could not add song to room queue.',
                              ),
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
                        ),
                      );
                  },
                ),
                StartInRoomTile(
                  title: video.title,
                  tracks: [video],
                  hostContext: this.context,
                  onBeforeStart: () => Navigator.pop(context),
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
    _exitListener?.dispose();
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      DesktopBrowserPlayer.instance.dispose();
    }
    WidgetsBinding.instance.removeObserver(this);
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
        onFriends: _openFriends,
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
      child: wide
          ? DesktopShell(
              selectedTab: tab,
              canPopActiveNav: _activeNav.canPop(),
              onBack: () {
                FocusManager.instance.primaryFocus?.unfocus();
                final nav = _navKeys[tab].currentState;
                if (nav != null && nav.canPop()) {
                  nav.pop();
                  setState(() {});
                } else if (tab != 0) {
                  setState(() => tab = 0);
                }
              },
              onSelectTab: _selectTab,
              searchController: searchController,
              onSearch: searchVideos,
              onProfile: _openProfile,
              onSettings: _openSettings,
              onFriends: _openFriends,
              onCollection: openCollection,
              onAlbum: openAlbum,
              onMore: showSongMenu,
              liked: FavoritesService.instance.items,
              albums: albums,
              recent: recent,
              centerChild: _TabPages(
                pages: pages,
                child: IndexedStack(
                  index: tab,
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      Navigator(
                        key: _navKeys[i],
                        observers: [_tabNavObservers[i]],
                        onGenerateRoute: (_) => MaterialPageRoute<void>(
                          builder: (context) => _TabPages.of(context)[i],
                        ),
                      ),
                  ],
                ),
              ),
            )
          : Scaffold(
              extendBody: true,
              body: SafeArea(
                bottom: false,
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
              bottomNavigationBar: AppBottomBar(
                selectedTab: tab,
                onSelectTab: _selectTab,
                showNav: true,
              ),
            ),
    );
  }

  void _push(Widget page) =>
      _activeNav.push(MaterialPageRoute<void>(builder: (_) => page));
  void _openSettings() => _push(const SettingsScreen());
  void _openFriends() => _push(const FriendsScreen());
  void _openProfile() => _push(
    UserProfileScreen(
      likedCount: liked.length,
      recentCount:
          AuthService.instance.currentUser?.playedCount ?? recent.length,
      onOpenSettings: _openSettings,
      onOpenTaste: () => _push(const TasteSetupScreen()),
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
