import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/media_models.dart';
import '../services/auth_service.dart';
import '../services/player_service.dart';
import '../services/recent_searches_service.dart';
import '../services/user_playlists_service.dart';
import '../widgets/media_tiles.dart';
import '../widgets/progressive_artwork.dart';
import '../widgets/spotify_ui.dart';
import 'room_screen.dart';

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
  final GlobalKey _searchBarKey = GlobalKey();
  bool _focused = false;
  bool _showAllSearchHistory = false;
  Timer? _suggestDebounce;
  List<String> _suggestions = const [];
  final Map<String, List<String>> _suggestCache = {};
  String _draftText = '';

  @override
  void initState() {
    super.initState();
    _draftText = widget.controller.text.trim();
    _focusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
  }

  @override
  void dispose() {
    _suggestDebounce?.cancel();
    widget.controller.removeListener(_handleTextChange);
    _scrollController.dispose();
    _focusNode
      ..removeListener(_handleFocusChange)
      ..dispose();
    super.dispose();
  }

  void _handleTextChange() {
    final next = widget.controller.text.trim();
    if (next == _draftText) return;
    _draftText = next;
    _suggestDebounce?.cancel();
    if (next.length < 2 || next.startsWith('http')) {
      if (_suggestions.isNotEmpty) {
        setState(() => _suggestions = const []);
      }
      return;
    }
    final key = next.toLowerCase();
    final cached = _suggestCache[key];
    if (cached != null) {
      setState(() => _suggestions = cached);
      return;
    }
    _suggestDebounce = Timer(
      const Duration(milliseconds: 280),
      () => _fetchSuggestions(next),
    );
  }

  Future<void> _fetchSuggestions(String q) async {
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) return;
    try {
      final uri = Uri.parse('$base/youtube/suggest')
          .replace(queryParameters: {'q': q});
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      if (!mounted || _draftText != q || response.statusCode != 200) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (data['suggestions'] as List? ?? [])
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
      _suggestCache[q.toLowerCase()] = items;
      setState(() => _suggestions = items);
    } catch (_) {}
  }

  void _submitSuggestion(String suggestion) {
    widget.controller.text = suggestion;
    widget.controller.selection = TextSelection.collapsed(
      offset: suggestion.length,
    );
    _focusNode.unfocus();
    setState(() => _suggestions = const []);
    widget.onSearch(suggestion);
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
        return TrackRow(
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

  List<Widget> _buildSearchResultSlivers(double bottomSpace) {
    final playlistCards = <SearchPlaylistCard>[];
    for (final pl in widget.communityPlaylists.take(2)) {
      playlistCards.add(
        SearchPlaylistCard(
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
          SearchPlaylistCard(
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
                style: TextStyle(color: spotifyMuted, fontSize: 14),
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
            bottom: (playlistCards.isEmpty && remainingSongs.isEmpty)
                ? bottomSpace
                : 4,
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
              remainingSongs.isEmpty ? bottomSpace : 12,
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
                          foregroundColor: spotifyMuted,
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
          padding: EdgeInsets.only(bottom: bottomSpace),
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
    setState(() => _showAllSearchHistory = false);
    widget.controller.clear();
    widget.onSearch('');
  }

  @override
  Widget build(BuildContext context) {
    final bottomSpace = _focused ? 12.0 : 240.0;
    final searchBar = KeyedSubtree(
      key: _searchBarKey,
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
                    color: spotifyBlack,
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
                    prefixIcon: const Icon(
                      Icons.search,
                      color: spotifyBlack,
                    ),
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
                                color: spotifyBlack,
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
                                color: spotifyBlack,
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
    );
    return Column(
      children: [
        if (_isSearchActive) searchBar,
        Expanded(
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              if (!_isSearchActive) ...[
                SliverToBoxAdapter(
                  child: Padding(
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
                            color: spotifyGreen,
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
                            backgroundColor: spotifySurface,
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
                SliverToBoxAdapter(child: searchBar),
              ],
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
      if (_focused &&
          _draftText.length >= 2 &&
          _suggestions.isNotEmpty &&
          (widget.query.isEmpty || _draftText != widget.query))
        SliverPadding(
          padding: EdgeInsets.only(bottom: bottomSpace),
          sliver: SliverList.builder(
            itemCount: _suggestions.length,
            itemBuilder: (context, i) {
              final s = _suggestions[i];
              return ListTile(
                leading: const Icon(Icons.search, color: spotifyMuted, size: 20),
                title: Text(
                  s,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.north_west,
                    color: spotifyMuted,
                    size: 18,
                  ),
                  onPressed: () {
                    widget.controller.text = s;
                    widget.controller.selection = TextSelection.collapsed(
                      offset: s.length,
                    );
                  },
                ),
                onTap: () => _submitSuggestion(s),
              );
            },
          ),
        )
      else if (widget.loading && widget.query.isNotEmpty)
        SliverList.builder(
          itemCount: 8,
          itemBuilder: (_, _) => const TrackSkeletonRow(),
        )
      else if (widget.query.isNotEmpty) ...[
        ..._buildSearchResultSlivers(bottomSpace),
      ] else if (_isSearchActive)
        AnimatedBuilder(
          animation: Listenable.merge([
            RecentSearchesService.instance,
            PlayerService.instance,
          ]),
          builder: (context, _) {
            final queries = RecentSearchesService.instance.queries;
            final recents = RecentSearchesService.instance.items;
            if (queries.isEmpty && recents.isEmpty) {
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
                        style: TextStyle(color: spotifyMuted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              );
            }
            final visibleQueries = _showAllSearchHistory
                ? queries
                : queries.take(5).toList();
            return SliverMainAxisGroup(
              slivers: [
                if (queries.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 12, 2),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Recent searches',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed:
                                RecentSearchesService.instance.clearQueries,
                            child: const Text(
                              'Clear',
                              style: TextStyle(
                                color: spotifyMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: visibleQueries.length,
                    itemBuilder: (context, i) {
                      final q = visibleQueries[i];
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.fromLTRB(18, 0, 8, 0),
                        leading: const Icon(
                          Icons.history,
                          color: spotifyMuted,
                          size: 20,
                        ),
                        title: Text(
                          q,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        trailing: IconButton(
                          onPressed: () =>
                              RecentSearchesService.instance.removeQuery(q),
                          icon: const Icon(
                            Icons.close,
                            color: spotifyMuted,
                            size: 18,
                          ),
                        ),
                        onTap: () => _submitSuggestion(q),
                      );
                    },
                  ),
                  if (queries.length > 5 && !_showAllSearchHistory)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          4,
                          18,
                          recents.isEmpty ? bottomSpace : 8,
                        ),
                        child: Center(
                          child: OutlinedButton(
                            onPressed: () =>
                                setState(() => _showAllSearchHistory = true),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              shape: const StadiumBorder(),
                            ),
                            child: const Text(
                              'See more',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (recents.isEmpty)
                    SliverToBoxAdapter(child: SizedBox(height: bottomSpace)),
                ],
                if (recents.isNotEmpty) ...[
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
                                color: spotifyMuted,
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
                    padding: EdgeInsets.only(bottom: bottomSpace),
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
                            fontSize: 13.5,
                            fontWeight: isCurrent
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isCurrent ? spotifyGreen : null,
                          ),
                        ),
                        subtitle: Text(
                          video.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: spotifyMuted,
                            fontSize: 11.5,
                          ),
                        ),
                        trailing: IconButton(
                          onPressed: () =>
                              RecentSearchesService.instance.remove(video.id),
                          icon: const Icon(
                            Icons.close,
                            color: spotifyMuted,
                            size: 18,
                          ),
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
          child: SectionHeading(
            title: 'Popular music videos',
            onSeeAll: () => widget.onCollection('Popular music videos'),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 240),
          sliver: SliverList.builder(
            itemCount: widget.videos.length,
            itemBuilder: (context, i) {
              final video = widget.videos[i];
              return TrackRow(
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
          ),
        ),
      ],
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
      final uri = Uri.parse(
        '$base/youtube/search/playlists',
      ).replace(queryParameters: params);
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
        final existingCommunityIds =
            _communityPlaylists.map((p) => p.id).toSet();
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
      backgroundColor: spotifyBlack,
      appBar: AppBar(
        backgroundColor: spotifyBlack,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Playlists · ${widget.query}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: _loadingInitial
          ? const Center(
              child: CircularProgressIndicator(color: spotifyGreen),
            )
          : totalCount == 0
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error ?? 'No playlists found',
                  style: TextStyle(
                    color: _error != null ? Colors.orangeAccent : spotifyMuted,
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
                        return SearchPlaylistCard(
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
                      return SearchPlaylistCard(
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
                    padding: const EdgeInsets.only(bottom: 220, top: 8),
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
