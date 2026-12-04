import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

const green = Color(0xff1ed760);
const black = Color(0xff121212);
const surface = Color(0xff242424);
const muted = Color(0xffb3b3b3);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  runApp(const YoutifyApp());
}

class Video {
  const Video({
    required this.id,
    required this.title,
    required this.artist,
    this.views = 'YouTube Music',
    this.duration = '',
  });
  final String id;
  final String title;
  final String artist;
  final String views;
  final String duration;
}

class MusicAlbum {
  const MusicAlbum({
    required this.playlistId,
    required this.title,
    required this.artist,
    required this.coverVideoId,
    this.coverUrl,
  });
  final String playlistId;
  final String title;
  final String artist;
  final String coverVideoId;
  final String? coverUrl;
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

const demoAlbums = <MusicAlbum>[
  MusicAlbum(
    playlistId: 'PLafSq5UblCNWzrBiEOwBeIdoU8AFXfTqp',
    title: 'YouTube Playlist',
    artist: 'YouTube Music',
    coverVideoId: 'yIzCBU0_LyY',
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
  final searchController = TextEditingController();
  List<Video> videos = demoVideos;
  List<MusicAlbum> albums = demoAlbums;
  final albumTracks = <String, List<Video>>{};
  final albumNextPageTokens = <String, String?>{};
  Video? activeVideo;
  String query = '';
  String? searchError;
  bool loading = false;
  int tab = 0;
  final liked = <String>{};
  final recent = <Video>[];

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
    final key = dotenv.env['YOUTUBE_API_KEY'] ?? '';
    if (search.isEmpty) return;
    if (key.isEmpty || key == 'YOUR_YOUTUBE_API_KEY') {
      setState(() => videos = demoVideos);
      return;
    }
    setState(() => loading = true);
    try {
      final uri = Uri.https('www.googleapis.com', '/youtube/v3/search', {
        'part': 'snippet',
        'type': 'video',
        'videoCategoryId': '10',
        'videoEmbeddable': 'true',
        'maxResults': '24',
        'q': search,
        'key': key,
      });
      final playlistUri = Uri.https(
        'www.googleapis.com',
        '/youtube/v3/search',
        {
          'part': 'snippet',
          'type': 'playlist',
          'maxResults': '10',
          'q': search,
          'key': key,
        },
      );
      final responses = await Future.wait([
        http.get(uri),
        http.get(playlistUri),
      ]);
      final response = responses[0];
      if (response.statusCode != 200) {
        throw Exception('YouTube search failed. Check the API key and quota.');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final found = (data['items'] as List).map((item) {
        final snippet = item['snippet'];
        return Video(
          id: item['id']['videoId'],
          title: snippet['title'],
          artist: snippet['channelTitle'],
        );
      }).toList();
      final foundAlbums = <MusicAlbum>[];
      if (responses[1].statusCode == 200) {
        final playlistData =
            jsonDecode(responses[1].body) as Map<String, dynamic>;
        for (final item in playlistData['items'] as List) {
          final playlistId = item['id']?['playlistId'];
          final snippet = item['snippet'];
          if (playlistId is String &&
              playlistId.isNotEmpty &&
              snippet != null) {
            final thumbs = snippet['thumbnails'] as Map<String, dynamic>?;
            final thumbUrl =
                (thumbs?['high']?['url'] ??
                        thumbs?['medium']?['url'] ??
                        thumbs?['default']?['url'])
                    as String?;
            final vidMatch = thumbUrl != null
                ? RegExp(r'/vi/([^/]+)/').firstMatch(thumbUrl)?.group(1)
                : null;
            foundAlbums.add(
              MusicAlbum(
                playlistId: playlistId,
                title: snippet['title'] as String? ?? 'YouTube Playlist',
                artist: snippet['channelTitle'] as String? ?? 'YouTube Music',
                coverVideoId: vidMatch ?? demoAlbums.first.coverVideoId,
                coverUrl: thumbUrl,
              ),
            );
          }
        }
      }
      if (mounted) {
        setState(() {
          videos = found;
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
    final key = dotenv.env['YOUTUBE_API_KEY'] ?? '';
    if (key.isEmpty || key == 'YOUR_YOUTUBE_API_KEY') {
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
        subtitle: 'Add YOUTUBE_API_KEY to load every song in this playlist.',
        coverVideoId: album.coverVideoId,
        tracks: preview,
        nextPageToken: null,
      );
    }

    final params = <String, String>{
      'part': 'snippet,contentDetails',
      'playlistId': album.playlistId,
      'maxResults': '50',
      'key': key,
    };
    if (pageToken != null) {
      params['pageToken'] = pageToken;
    }
    final itemsUri = Uri.https(
      'www.googleapis.com',
      '/youtube/v3/playlistItems',
      params,
    );

    http.Response? metaResponse;
    late http.Response itemsResponse;
    if (pageToken == null) {
      final playlistUri = Uri.https(
        'www.googleapis.com',
        '/youtube/v3/playlists',
        {'part': 'snippet', 'id': album.playlistId, 'key': key},
      );
      final responses = await Future.wait([
        http.get(playlistUri),
        http.get(itemsUri),
      ]);
      metaResponse = responses[0];
      itemsResponse = responses[1];
    } else {
      itemsResponse = await http.get(itemsUri);
    }

    var resolvedTitle = album.title;
    var resolvedArtist = album.artist;
    if (metaResponse != null && metaResponse.statusCode == 200) {
      final playlistData =
          jsonDecode(metaResponse.body) as Map<String, dynamic>;
      final playlistItems = playlistData['items'] as List;
      if (playlistItems.isNotEmpty) {
        final snippet = playlistItems.first['snippet'];
        resolvedTitle = snippet['title'] as String? ?? resolvedTitle;
        resolvedArtist = snippet['channelTitle'] as String? ?? resolvedArtist;
      }
    }

    if (itemsResponse.statusCode != 200) {
      throw Exception('Could not load the songs in this playlist.');
    }
    final data = jsonDecode(itemsResponse.body) as Map<String, dynamic>;
    final pageTracks = <Video>[];
    for (final item in data['items'] as List) {
      final track = item['snippet'];
      final resource = track['resourceId'];
      final videoId = resource?['videoId'];
      final title = track['title'] as String? ?? '';
      if (videoId is String &&
          videoId.isNotEmpty &&
          title != 'Deleted video' &&
          title != 'Private video') {
        pageTracks.add(
          Video(
            id: videoId,
            title: title,
            artist:
                track['videoOwnerChannelTitle'] as String? ??
                track['channelTitle'] as String? ??
                resolvedArtist,
          ),
        );
      }
    }
    final nextToken = data['nextPageToken'] as String?;
    final existing = pageToken == null
        ? <Video>[]
        : (albumTracks[album.playlistId] ?? <Video>[]);
    final combined = [...existing, ...pageTracks];
    final resolvedCoverId = combined.isNotEmpty
        ? combined.first.id
        : album.coverVideoId;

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
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CollectionScreen(
          title: currentAlbum.title,
          subtitle: 'Playlist · ${currentAlbum.artist}',
          videos: cachedTracks,
          coverVideoId: currentAlbum.coverVideoId,
          coverUrl: currentAlbum.coverUrl,
          initialNextPageToken: cachedNextToken,
          onLoadPage: (pageToken) => _loadAlbumPage(currentAlbum, pageToken),
          onPlay: play,
          onMore: showSongMenu,
          activeVideo: activeVideo,
          onResume: play,
        ),
      ),
    );
  }

  void play(Video video) {
    setState(() {
      activeVideo = video;
      recent.removeWhere((item) => item.id == video.id);
      recent.insert(0, video);
    });
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          video: video,
          isLiked: liked.contains(video.id),
          onLike: () => setState(
            () => liked.contains(video.id)
                ? liked.remove(video.id)
                : liked.add(video.id),
          ),
        ),
      ),
    );
  }

  void openCollection(String title, {List<Video>? items}) {
    final collection =
        items ??
        (title == 'Liked Songs'
            ? videos.where((video) => liked.contains(video.id)).toList()
            : title.toLowerCase().contains('recent') && recent.isNotEmpty
            ? recent
            : videos);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CollectionScreen(
          title: title,
          videos: collection,
          onPlay: play,
          onMore: showSongMenu,
          activeVideo: activeVideo,
          onResume: play,
        ),
      ),
    );
  }

  void showSongMenu(Video video) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_arrow),
              title: Text('Play ${video.title}'),
              onTap: () {
                Navigator.pop(context);
                play(video);
              },
            ),
            ListTile(
              leading: const Icon(Icons.favorite_border),
              title: Text(
                liked.contains(video.id)
                    ? 'Remove from Liked Songs'
                    : 'Add to Liked Songs',
              ),
              onTap: () {
                setState(
                  () => liked.contains(video.id)
                      ? liked.remove(video.id)
                      : liked.add(video.id),
                );
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.queue_music),
              title: const Text('Add to queue'),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Added to your queue')),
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
    );
  }

  void showShare(Video video) {
    showModalBottomSheet<void>(
      context: context,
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
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 850;
    final pages = [
      HomeTab(
        videos: videos,
        albums: albums,
        onPlay: play,
        onAlbum: openAlbum,
        onCollection: openCollection,
        onSettings: _openSettings,
        onProfile: _openProfile,
      ),
      SearchTab(
        controller: searchController,
        videos: videos,
        albums: albums,
        query: query,
        error: searchError,
        loading: loading,
        onSearch: searchVideos,
        onPlay: play,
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
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Row(
          children: [
            if (wide)
              _SideNavigation(
                selected: tab,
                onSelect: (index) => setState(() => tab = index),
                onProfile: _openProfile,
                onSettings: _openSettings,
                onCollection: openCollection,
              ),
            Expanded(
              child: IndexedStack(index: tab, children: pages),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (activeVideo != null)
            _MiniPlayer(video: activeVideo!, onTap: () => play(activeVideo!)),
          if (!wide)
            NavigationBar(
              height: 67,
              backgroundColor: Colors.black,
              indicatorColor: Colors.transparent,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: tab,
              onDestinationSelected: (index) => setState(() => tab = index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_filled, color: green),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.search),
                  selectedIcon: Icon(Icons.search, color: green),
                  label: 'Search',
                ),
                NavigationDestination(
                  icon: Icon(Icons.library_music_outlined),
                  selectedIcon: Icon(Icons.library_music, color: green),
                  label: 'Your Library',
                ),
              ],
            ),
        ],
      ),
    );
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  void _openSettings() =>
      _push(SettingsScreen(activeVideo: activeVideo, onResume: play));
  void _openProfile() =>
      _push(ProfileScreen(activeVideo: activeVideo, onResume: play));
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
  final void Function(String, {List<Video>? items}) onCollection;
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
        const Row(
          children: [
            Icon(Icons.graphic_eq, color: green, size: 30),
            SizedBox(width: 8),
            Text(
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
    required this.albums,
    required this.onPlay,
    required this.onAlbum,
    required this.onCollection,
    required this.onSettings,
    required this.onProfile,
  });
  final List<Video> videos;
  final List<MusicAlbum> albums;
  final ValueChanged<Video> onPlay;
  final ValueChanged<MusicAlbum> onAlbum;
  final void Function(String, {List<Video>? items}) onCollection;
  final VoidCallback onSettings;
  final VoidCallback onProfile;
  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverToBoxAdapter(
        child: _HomeHeader(onSettings: onSettings, onProfile: onProfile),
      ),
      const SliverToBoxAdapter(child: _FilterRow()),
      SliverToBoxAdapter(
        child: _SectionHeading(
          title: 'Jump back in',
          onSeeAll: () => onCollection('Recently played'),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        sliver: SliverGrid.builder(
          itemCount: videos.take(6).length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: MediaQuery.sizeOf(context).width > 650 ? 3 : 2,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 2.7,
          ),
          itemBuilder: (context, i) =>
              _QuickTile(video: videos[i], onTap: () => onPlay(videos[i])),
        ),
      ),
      SliverToBoxAdapter(
        child: _SectionHeading(
          title: 'Your top mixes',
          onSeeAll: () => onCollection('Your top mixes'),
        ),
      ),
      SliverToBoxAdapter(
        child: _VideoShelf(
          videos: videos,
          onPlay: onPlay,
          subtitle: 'Playlist · Made for you',
        ),
      ),
      SliverToBoxAdapter(
        child: _SectionHeading(
          title: 'Albums & playlists',
          onSeeAll: () => onCollection('Albums & playlists'),
        ),
      ),
      SliverToBoxAdapter(
        child: _AlbumShelf(albums: albums, onTap: onAlbum),
      ),
      SliverToBoxAdapter(
        child: _SectionHeading(
          title: 'Recently played',
          onSeeAll: () => onCollection('Recently played'),
        ),
      ),
      SliverToBoxAdapter(
        child: _VideoShelf(
          videos: videos.reversed.toList(),
          onPlay: onPlay,
          subtitle: 'Music video · YouTube Music',
        ),
      ),
      SliverToBoxAdapter(
        child: _SectionHeading(
          title: 'Music videos',
          onSeeAll: () => onCollection('Music videos'),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        sliver: SliverGrid.builder(
          itemCount: videos.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: MediaQuery.sizeOf(context).width > 850
                ? 4
                : MediaQuery.sizeOf(context).width > 600
                ? 3
                : 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
            childAspectRatio: .76,
          ),
          itemBuilder: (context, i) =>
              _CoverCard(video: videos[i], onTap: () => onPlay(videos[i])),
        ),
      ),
    ],
  );
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.onSettings, required this.onProfile});
  final VoidCallback onSettings;
  final VoidCallback onProfile;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'Good evening',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -.5,
            ),
          ),
        ),
        IconButton(
          onPressed: onSettings,
          icon: const Icon(Icons.settings_outlined, color: muted),
        ),
        InkWell(
          onTap: onProfile,
          child: const CircleAvatar(
            radius: 17,
            backgroundColor: Color(0xff444444),
            child: Icon(Icons.person, size: 19),
          ),
        ),
      ],
    ),
  );
}

class _FilterRow extends StatefulWidget {
  const _FilterRow();
  @override
  State<_FilterRow> createState() => _FilterRowState();
}

class _FilterRowState extends State<_FilterRow> {
  String selected = 'All';
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 42,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
    child: Chip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? black : Colors.white,
        ),
      ),
      backgroundColor: selected ? Colors.white : surface,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 5),
    ),
  );
}

class SearchTab extends StatelessWidget {
  const SearchTab({
    super.key,
    required this.controller,
    required this.videos,
    required this.albums,
    required this.query,
    required this.error,
    required this.loading,
    required this.onSearch,
    required this.onPlay,
    required this.onCollection,
    required this.onAlbum,
  });
  final TextEditingController controller;
  final List<Video> videos;
  final List<MusicAlbum> albums;
  final String query;
  final String? error;
  final bool loading;
  final ValueChanged<String> onSearch;
  final ValueChanged<Video> onPlay;
  final void Function(String, {List<Video>? items}) onCollection;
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
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
          child: Text(
            query.isEmpty ? 'Search' : 'Search results',
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(5),
            ),
            child: TextField(
              controller: controller,
              onSubmitted: onSearch,
              style: const TextStyle(color: black),
              decoration: InputDecoration(
                hintText: 'Search songs or paste YouTube playlist URL',
                hintStyle: const TextStyle(color: Color(0xff707070)),
                prefixIcon: const Icon(Icons.search, color: black),
                suffixIcon: IconButton(
                  onPressed: () => onSearch(controller.text),
                  icon: const Icon(Icons.arrow_forward, color: black),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ),
      ),
      if (error != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              error!,
              style: const TextStyle(color: Colors.orangeAccent),
            ),
          ),
        ),
      if (loading && query.isNotEmpty) ...[
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, 10),
            child: _SkeletonBox(width: 150, height: 18),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          sliver: SliverGrid.builder(
            itemCount: 6,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width > 650 ? 3 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
              childAspectRatio: .76,
            ),
            itemBuilder: (_, _) => const _CardSkeleton(),
          ),
        ),
      ] else if (query.isNotEmpty) ...[
        if (albums.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 6),
              child: Text(
                'Albums & playlists',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _AlbumShelf(albums: albums, onTap: onAlbum),
          ),
        ],
        SliverToBoxAdapter(
          child: _SectionHeading(
            title: 'Songs and videos',
            onSeeAll: () => onCollection('Search results', items: videos),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          sliver: SliverGrid.builder(
            itemCount: videos.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width > 650 ? 3 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
              childAspectRatio: .76,
            ),
            itemBuilder: (context, i) =>
                _CoverCard(video: videos[i], onTap: () => onPlay(videos[i])),
          ),
        ),
      ] else ...[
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
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          sliver: SliverGrid.count(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.75,
            children: genres
                .map(
                  (genre) => InkWell(
                    onTap: () => onSearch('${genre.$1} music video'),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: genre.$2,
                        borderRadius: BorderRadius.circular(6),
                      ),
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
                )
                .toList(),
          ),
        ),
        SliverToBoxAdapter(
          child: _SectionHeading(
            title: 'Popular music videos',
            onSeeAll: () => onCollection('Popular music videos'),
          ),
        ),
        SliverToBoxAdapter(
          child: _VideoShelf(
            videos: videos,
            onPlay: onPlay,
            subtitle: 'Music video · YouTube Music',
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
  final void Function(String, {List<Video>? items}) onCollection;
  final VoidCallback onSettings;
  final VoidCallback onProfile;
  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  String filter = 'Playlists';
  bool grid = false;
  @override
  Widget build(BuildContext context) {
    final sourceItems = filter == 'Liked Songs'
        ? widget.videos
              .where((video) => widget.liked.contains(video.id))
              .toList()
        : widget.videos;
    final seenArtists = <String>{};
    final items = filter == 'Artists'
        ? sourceItems.where((video) => seenArtists.add(video.artist)).toList()
        : sourceItems;
    final showLikedCard = filter == 'Playlists';
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 18),
            child: Row(
              children: [
                InkWell(
                  onTap: widget.onProfile,
                  child: const CircleAvatar(
                    radius: 19,
                    backgroundColor: Color(0xff444444),
                    child: Icon(Icons.person, size: 20),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Your Library',
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  onPressed: widget.onSettings,
                  icon: const Icon(Icons.settings_outlined),
                ),
                IconButton(
                  onPressed: () => setState(() => grid = !grid),
                  icon: Icon(grid ? Icons.view_list : Icons.grid_view),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children:
                  ['Playlists', 'Artists', 'Albums', 'Videos', 'Liked Songs']
                      .map(
                        (label) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () => setState(() => filter = label),
                            child: _FilterChip(
                              label: label,
                              selected: filter == label,
                            ),
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            child: Row(
              children: [
                const Icon(Icons.swap_vert, size: 18),
                const SizedBox(width: 8),
                Text(
                  filter == 'Playlists' ? 'Recently played' : filter,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '${filter == 'Albums' ? widget.albums.length : items.length} items',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        if (filter == 'Albums')
          grid
              ? SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 5, 16, 24),
                  sliver: SliverGrid.builder(
                    itemCount: widget.albums.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: .8,
                        ),
                    itemBuilder: (context, i) {
                      final album = widget.albums[i];
                      return _CoverCard(
                        video: Video(
                          id: album.coverVideoId,
                          title: album.title,
                          artist: album.artist,
                        ),
                        subtitle: 'Album · ${album.artist}',
                        imageUrl: album.coverUrl,
                        onTap: () => widget.onAlbum(album),
                      );
                    },
                  ),
                )
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  sliver: SliverList.builder(
                    itemCount: widget.albums.length,
                    itemBuilder: (context, i) {
                      final album = widget.albums[i];
                      return _LibraryRow(
                        title: album.title,
                        subtitle: 'Album · ${album.artist}',
                        video: Video(
                          id: album.coverVideoId,
                          title: album.title,
                          artist: album.artist,
                        ),
                        onTap: () => widget.onAlbum(album),
                      );
                    },
                  ),
                )
        else if (grid)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 5, 16, 24),
            sliver: SliverGrid.builder(
              itemCount:
                  items.length + (showLikedCard ? 1 + widget.albums.length : 0),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: .8,
              ),
              itemBuilder: (context, i) {
                if (showLikedCard && i == 0) {
                  return _LikedSongsCard(
                    count: widget.liked.length,
                    onTap: () => setState(() => filter = 'Liked Songs'),
                  );
                }
                final albumIndex = i - (showLikedCard ? 1 : 0);
                if (showLikedCard && albumIndex < widget.albums.length) {
                  final album = widget.albums[albumIndex];
                  return _CoverCard(
                    video: Video(
                      id: album.coverVideoId,
                      title: album.title,
                      artist: album.artist,
                    ),
                    subtitle: 'Album · ${album.artist}',
                    onTap: () => widget.onAlbum(album),
                  );
                }
                final videoIndex =
                    i - (showLikedCard ? 1 + widget.albums.length : 0);
                return _CoverCard(
                  video: items[videoIndex],
                  onTap: () => widget.onPlay(items[videoIndex]),
                );
              },
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  if (i == 0) {
                    return _LibraryRow(
                      title: 'Liked Songs',
                      subtitle: '${widget.liked.length} liked songs',
                      icon: Icons.favorite,
                      color: const Color(0xff5364d6),
                      onTap: () => setState(() => filter = 'Liked Songs'),
                    );
                  }
                  final albumCount = showLikedCard ? widget.albums.length : 0;
                  if (showLikedCard && i - 1 < albumCount) {
                    final album = widget.albums[i - 1];
                    return _LibraryRow(
                      title: album.title,
                      subtitle: 'Album · ${album.artist}',
                      video: Video(
                        id: album.coverVideoId,
                        title: album.title,
                        artist: album.artist,
                      ),
                      onTap: () => widget.onAlbum(album),
                    );
                  }
                  if (items.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Your liked videos will appear here.',
                        style: TextStyle(color: muted),
                      ),
                    );
                  }
                  final video = items[(i - 1 - albumCount) % items.length];
                  final title = filter == 'Artists'
                      ? video.artist
                      : video.title;
                  final subtitle = filter == 'Artists'
                      ? 'Artist · YouTube Music'
                      : 'Music video · ${video.artist}';
                  return _LibraryRow(
                    title: title,
                    subtitle: subtitle,
                    video: video,
                    onTap: () => widget.onCollection(title, items: items),
                    onMore: () => widget.onMore(video),
                  );
                },
                childCount:
                    1 +
                    (showLikedCard ? widget.albums.length : 0) +
                    (items.isEmpty ? 1 : items.length),
              ),
            ),
          ),
      ],
    );
  }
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
    this.initialNextPageToken,
    this.onLoadPage,
    required this.onPlay,
    required this.onMore,
    this.activeVideo,
    this.onResume,
  });
  final String title;
  final String? subtitle;
  final List<Video> videos;
  final String? coverVideoId;
  final String? coverUrl;
  final String? initialNextPageToken;
  final AlbumPageLoader? onLoadPage;
  final ValueChanged<Video> onPlay;
  final ValueChanged<Video> onMore;
  final Video? activeVideo;
  final ValueChanged<Video>? onResume;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  final _scrollController = ScrollController();
  late String _title;
  late String? _subtitle;
  late String? _coverVideoId;
  late List<Video> _videos;
  String? _nextPageToken;
  bool _initialLoading = false;
  bool _loadingMore = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _title = widget.title;
    _subtitle = widget.subtitle;
    _coverVideoId = widget.coverVideoId;
    _videos = List<Video>.from(widget.videos);
    _nextPageToken = widget.initialNextPageToken;
    _scrollController.addListener(_onScroll);
    if (_videos.isEmpty && widget.onLoadPage != null) {
      _fetchPage(null, isInitial: true);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients ||
        _loadingMore ||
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

  @override
  Widget build(BuildContext context) {
    final skeletonCount = _initialLoading ? 8 : (_loadingMore ? 4 : 0);
    return Scaffold(
      bottomNavigationBar: widget.activeVideo != null
          ? _MiniPlayer(
              video: widget.activeVideo!,
              onTap: () => widget.onResume?.call(widget.activeVideo!),
            )
          : null,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff354044), black],
            stops: [0, .48],
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () {},
                        icon: const Icon(Icons.more_horiz),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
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
                              : (_videos.isEmpty ? null : _videos.first),
                          imageUrl: widget.coverUrl,
                          size: 220,
                          radius: 4,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        _title,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _subtitle ??
                            'A collection of music videos picked for you.',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                      const SizedBox(height: 16),
                      const Row(
                        children: [
                          CircleAvatar(
                            radius: 13,
                            backgroundColor: Color(0xff444444),
                            child: Icon(
                              Icons.graphic_eq,
                              size: 15,
                              color: green,
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'youtify',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(
                              Icons.favorite_border,
                              color: muted,
                            ),
                          ),
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(
                              Icons.download_for_offline_outlined,
                              color: muted,
                            ),
                          ),
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.more_horiz, color: muted),
                          ),
                          const Spacer(),
                          IconButton.filled(
                            onPressed: _videos.isEmpty
                                ? null
                                : () => widget.onPlay(_videos.first),
                            style: IconButton.styleFrom(
                              backgroundColor: green,
                              foregroundColor: black,
                              fixedSize: const Size(56, 56),
                            ),
                            icon: const Icon(Icons.play_arrow, size: 32),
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
              SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (index < _videos.length) {
                    final video = _videos[index];
                    return _TrackRow(
                      index: index,
                      video: video,
                      onTap: () => widget.onPlay(video),
                      onMore: () => widget.onMore(video),
                    );
                  }
                  return const _TrackSkeletonRow();
                }, childCount: _videos.length + skeletonCount),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 30)),
            ],
          ),
        ),
      ),
    );
  }
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.video,
    required this.isLiked,
    required this.onLike,
  });
  final Video video;
  final bool isLiked;
  final VoidCallback onLike;
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final YoutubePlayerController controller;
  bool showLyrics = false;
  bool liked = false;
  @override
  void initState() {
    super.initState();
    liked = widget.isLiked;
    controller = YoutubePlayerController.fromVideoId(
      videoId: widget.video.id,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        playsInline: true,
        strictRelatedVideos: true,
        origin: 'https://www.youtube-nocookie.com',
      ),
    );
  }

  @override
  void dispose() {
    controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: black,
    appBar: AppBar(
      backgroundColor: black,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.keyboard_arrow_down, size: 30),
      ),
      title: const Column(
        children: [
          Text(
            'PLAYING FROM MUSIC VIDEOS',
            style: TextStyle(fontSize: 9, letterSpacing: 1.3, color: muted),
          ),
          Text(
            'Youtify',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      centerTitle: true,
      actions: [
        IconButton(
          onPressed: () => _listeningOn(context),
          icon: const Icon(Icons.devices_outlined),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        StreamBuilder<YoutubePlayerValue>(
          stream: controller.stream,
          initialData: controller.value,
          builder: (context, snapshot) {
            final value = snapshot.data ?? controller.value;
            if ([101, 150, 152].contains(value.error.code))
              return _Unavailable(video: widget.video);
            return ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: YoutubePlayer(controller: controller, aspectRatio: 16 / 9),
            );
          },
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.video.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    widget.video.artist,
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                setState(() => liked = !liked);
                widget.onLike();
              },
              icon: Icon(
                liked ? Icons.favorite : Icons.favorite_border,
                color: liked ? green : muted,
                size: 26,
              ),
            ),
            IconButton(
              onPressed: () => _more(context),
              icon: const Icon(Icons.more_horiz, color: muted),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(height: 1, color: const Color(0xff303030)),
        const SizedBox(height: 14),
        Row(
          children: [
            const CircleAvatar(
              radius: 22,
              backgroundColor: Color(0xff313131),
              child: Icon(Icons.graphic_eq, color: green),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.video.artist,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'YouTube music video',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
            FilledButton(
              onPressed: () {},
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: black,
                minimumSize: const Size(90, 34),
              ),
              child: const Text(
                'Follow',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _playerTab(
                'Video',
                !showLyrics,
                () => setState(() => showLyrics = false),
              ),
            ),
            Expanded(
              child: _playerTab(
                'Lyrics',
                showLyrics,
                () => setState(() => showLyrics = true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (showLyrics)
          Container(
            height: 235,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lyrics_outlined, color: green, size: 36),
                SizedBox(height: 12),
                Text(
                  'Lyrics aren’t available yet',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 6),
                Text(
                  'You can still enjoy the music video while we find the words.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.queue_music, color: green),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Up next',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'More music videos for you',
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.keyboard_arrow_right, color: muted),
              ],
            ),
          ),
      ],
    ),
  );
  Widget _playerTab(String text, bool selected, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Column(
      children: [
        Text(
          text,
          style: TextStyle(
            color: selected ? Colors.white : muted,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 9),
        Container(height: 2, color: selected ? green : Colors.transparent),
      ],
    ),
  );
  void _more(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xff282828),
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.favorite_border),
            title: const Text('Add to Liked Songs'),
            onTap: () {
              Navigator.pop(context);
              widget.onLike();
              setState(() => liked = !liked);
            },
          ),
          ListTile(
            leading: const Icon(Icons.queue_music),
            title: const Text('Add to queue'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: const Text('Share'),
            onTap: () {
              Navigator.pop(context);
              launchUrl(
                Uri.https('www.youtube.com', '/watch', {'v': widget.video.id}),
                mode: LaunchMode.externalApplication,
              );
            },
          ),
        ],
      ),
    ),
  );
  void _listeningOn(BuildContext context) => showModalBottomSheet<void>(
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
              leading: Icon(Icons.phone_android, color: green),
              title: Text('This device'),
              subtitle: Text('Currently playing here'),
            ),
            ListTile(
              leading: Icon(Icons.speaker_outlined),
              title: Text('Connect to a speaker'),
              subtitle: Text('Devices on your network'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.video});
  final Video video;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 9,
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xff202020),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.ondemand_video_outlined, size: 32, color: muted),
            const SizedBox(height: 8),
            const Text(
              'This video can’t play in the app',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'The owner limits embedded playback.',
              style: TextStyle(color: muted, fontSize: 11),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => launchUrl(
                Uri.https('www.youtube.com', '/watch', {'v': video.id}),
                mode: LaunchMode.externalApplication,
              ),
              style: FilledButton.styleFrom(
                backgroundColor: green,
                foregroundColor: black,
              ),
              child: const Text('Watch on YouTube'),
            ),
          ],
        ),
      ),
    ),
  );
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.activeVideo, this.onResume});
  final Video? activeVideo;
  final ValueChanged<Video>? onResume;
  static const options = [
    'Account',
    'Data Saver',
    'Language',
    'Playback',
    'Explicit Content',
    'Devices',
    'Social',
    'Audio Quality',
    'Storage',
    'About Youtify',
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: black,
    appBar: AppBar(
      backgroundColor: surface,
      title: const Text(
        'Settings',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    bottomNavigationBar: activeVideo != null
        ? _MiniPlayer(
            video: activeVideo!,
            onTap: () => onResume?.call(activeVideo!),
          )
        : null,
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          leading: const CircleAvatar(
            backgroundColor: Color(0xff444444),
            child: Icon(Icons.person),
          ),
          title: const Text(
            'Your profile',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: const Text(
            'View your Youtify profile',
            style: TextStyle(color: muted),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  ProfileScreen(activeVideo: activeVideo, onResume: onResume),
            ),
          ),
        ),
        const Divider(color: Color(0xff333333)),
        ...options.map(
          (title) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title, style: const TextStyle(fontSize: 14)),
            trailing: const Icon(Icons.chevron_right, color: muted, size: 20),
            onTap: () {},
          ),
        ),
      ],
    ),
  );
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.activeVideo, this.onResume});
  final Video? activeVideo;
  final ValueChanged<Video>? onResume;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: black,
    appBar: AppBar(
      backgroundColor: black,
      title: const Text('Profile'),
      actions: [
        IconButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  SettingsScreen(activeVideo: activeVideo, onResume: onResume),
            ),
          ),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    ),
    bottomNavigationBar: activeVideo != null
        ? _MiniPlayer(
            video: activeVideo!,
            onTap: () => onResume?.call(activeVideo!),
          )
        : null,
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 22),
        const Center(
          child: CircleAvatar(
            radius: 55,
            backgroundColor: Color(0xff333333),
            child: Icon(Icons.person, size: 55, color: muted),
          ),
        ),
        const SizedBox(height: 18),
        const Center(
          child: Text(
            'Music lover',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: 8),
        const Center(
          child: Text(
            'Your listening, your way.',
            style: TextStyle(color: muted),
          ),
        ),
        const SizedBox(height: 25),
        Center(
          child: OutlinedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const TasteSetupScreen()),
            ),
            child: const Text('Personalize your music'),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const AccountAccessScreen(),
              ),
            ),
            child: const Text('Sign in or create an account'),
          ),
        ),
        const SizedBox(height: 26),
        const Text(
          'Your playlists',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        const _LibraryRow(
          title: 'Liked Songs',
          subtitle: 'Your favorite videos in one place',
          icon: Icons.favorite,
          color: Color(0xff5364d6),
        ),
        const _LibraryRow(
          title: 'Recently Played',
          subtitle: 'Pick up where you left off',
          icon: Icons.history,
          color: Color(0xff40717a),
        ),
      ],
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

class AccountAccessScreen extends StatelessWidget {
  const AccountAccessScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: black,
    appBar: AppBar(
      backgroundColor: black,
      title: const Text('Welcome to Youtify'),
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.graphic_eq, size: 66, color: green),
            const SizedBox(height: 18),
            const Text(
              'Music sounds better together.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => _openEmail(context),
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: black,
                  minimumSize: const Size(0, 50),
                ),
                child: const Text(
                  'Create account',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => _openEmail(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 50),
                ),
                child: const Text('Log in'),
              ),
            ),
            const SizedBox(height: 15),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Continue as guest',
                style: TextStyle(color: muted),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  void _openEmail(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const AccountFormScreen()),
  );
}

class AccountFormScreen extends StatefulWidget {
  const AccountFormScreen({super.key});
  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<AccountFormScreen> {
  final email = TextEditingController();
  final name = TextEditingController();
  final password = TextEditingController();
  @override
  void dispose() {
    email.dispose();
    name.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: black,
    appBar: AppBar(
      backgroundColor: black,
      title: const Text('Create your account'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'Your music starts here',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 7),
        const Text(
          'Set up a profile to make Youtify yours.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 25),
        _accountField(
          'Email address',
          email,
          keyboard: TextInputType.emailAddress,
        ),
        const SizedBox(height: 14),
        _accountField('Name', name),
        const SizedBox(height: 14),
        _accountField('Password', password, obscure: true),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const TasteSetupScreen(finishToHome: true),
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: green,
            foregroundColor: black,
            minimumSize: const Size(0, 50),
          ),
          child: const Text(
            'Continue',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Account setup is a UI preview. Sign in will be connected later.',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted, fontSize: 11),
        ),
      ],
    ),
  );
  Widget _accountField(
    String label,
    TextEditingController controller, {
    bool obscure = false,
    TextInputType? keyboard,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 7),
      TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        decoration: InputDecoration(
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(5),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    ],
  );
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.video, required this.onTap});
  final Video video;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0xff333333),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: _Thumbnail(video: video, size: 40),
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
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    video.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9, color: muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.devices_outlined, size: 18, color: muted),
            const SizedBox(width: 13),
            const Icon(Icons.play_circle_filled, size: 29, color: Colors.white),
          ],
        ),
      ),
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
            onTap: () => onTap(album),
          ),
        );
      },
    ),
  );
}

class _VideoShelf extends StatelessWidget {
  const _VideoShelf({
    required this.videos,
    required this.onPlay,
    required this.subtitle,
  });
  final List<Video> videos;
  final ValueChanged<Video> onPlay;
  final String subtitle;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 229,
    child: ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      scrollDirection: Axis.horizontal,
      itemCount: videos.length,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (context, i) => SizedBox(
        width: 150,
        child: _CoverCard(
          video: videos[i],
          subtitle: subtitle,
          onTap: () => onPlay(videos[i]),
        ),
      ),
    ),
  );
}

class _CoverCard extends StatelessWidget {
  const _CoverCard({
    required this.video,
    required this.onTap,
    this.subtitle,
    this.imageUrl,
  });
  final Video video;
  final VoidCallback onTap;
  final String? subtitle;
  final String? imageUrl;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(7),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: _Thumbnail(video: video, imageUrl: imageUrl),
                ),
                Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: green,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow,
                        color: black,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            video.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle ?? video.artist,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, height: 1.35, color: muted),
          ),
        ],
      ),
    ),
  );
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.video, required this.onTap});
  final Video video;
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
            AspectRatio(aspectRatio: 1, child: _Thumbnail(video: video)),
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
  const _Thumbnail({required this.video, this.size, this.imageUrl});
  final Video video;
  final double? size;
  final String? imageUrl;
  @override
  Widget build(BuildContext context) => Image.network(
    imageUrl ?? 'https://i.ytimg.com/vi/${video.id}/hqdefault.jpg',
    width: size,
    height: size,
    fit: BoxFit.cover,
    errorBuilder: (_, __, ___) => Container(
      color: const Color(0xff333333),
      alignment: Alignment.center,
      child: const Icon(Icons.music_note, color: muted, size: 36),
    ),
  );
}

class _LikedSongsCard extends StatelessWidget {
  const _LikedSongsCard({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff5038a5), Color(0xff263b88)],
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          const Icon(Icons.favorite, size: 36),
          const Spacer(),
          const Text(
            'Liked Songs',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          Text(
            '$count liked videos',
            style: const TextStyle(fontSize: 11, color: Color(0xffe0e0e0)),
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
    this.onMore,
  });
  final String title;
  final String subtitle;
  final Video? video;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onMore;
  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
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
    trailing: IconButton(
      onPressed: onMore,
      icon: const Icon(Icons.more_vert, color: muted, size: 20),
    ),
  );
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.index,
    required this.video,
    required this.onTap,
    required this.onMore,
  });
  final int index;
  final Video video;
  final VoidCallback onTap;
  final VoidCallback onMore;
  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
    leading: SizedBox(
      width: 29,
      child: Center(
        child: Text(
          '${index + 1}',
          style: const TextStyle(color: muted, fontSize: 13),
        ),
      ),
    ),
    title: Text(
      video.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(
      video.artist,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: muted, fontSize: 11),
    ),
    trailing: IconButton(
      onPressed: onMore,
      icon: const Icon(Icons.more_vert, size: 20, color: muted),
    ),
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
    padding: EdgeInsets.all(8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _SkeletonBox(height: double.infinity, radius: 5)),
        SizedBox(height: 10),
        _SkeletonBox(width: 110, height: 12),
        SizedBox(height: 6),
        _SkeletonBox(width: 75, height: 10),
      ],
    ),
  );
}
