import 'package:flutter/material.dart';

import '../models/media_models.dart';
import '../services/artwork_color_service.dart';
import '../services/auth_service.dart';
import '../services/availability_service.dart';
import '../services/favorites_service.dart';
import '../services/liked_playlists_service.dart';
import '../services/user_playlists_service.dart';
import '../widgets/media_tiles.dart';
import '../widgets/playlist_sheets.dart';
import '../widgets/spotify_ui.dart';
import 'room_screen.dart';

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
  bool _poppedOnDelete = false;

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
                    color: _sortMode == option.$1 ? spotifyGreen : Colors.white,
                  ),
                ),
                trailing: _sortMode == option.$1
                    ? const Icon(Icons.check, color: spotifyGreen)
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
      final page = await widget.onLoadPage!(pageToken);
      if (!mounted) return;
      final existingIds = _videos.map((v) => v.id).toSet();
      final merged = List<Video>.from(_videos);
      for (final track in page.tracks) {
        if (existingIds.add(track.id)) {
          merged.add(track);
        }
      }
      setState(() {
        if (page.title != null && page.title!.isNotEmpty) {
          _title = page.title!;
        }
        if (page.subtitle != null && page.subtitle!.isNotEmpty) {
          _subtitle = page.subtitle!;
        }
        if (page.coverVideoId != null && page.coverVideoId!.isNotEmpty) {
          _coverVideoId ??= page.coverVideoId;
        }
        _videos = merged;
        _nextPageToken = page.nextPageToken;
        _initialLoading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString().replaceFirst('Exception: ', '');
        _initialLoading = false;
        _loadingMore = false;
      });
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
                          style: TextStyle(color: spotifyMuted, fontSize: 12),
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
                          color: isLiked ? spotifyGreen : null,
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
          backgroundColor: spotifyBlack,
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
                            colors: [_bgColor, spotifyBlack],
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
                                                ? spotifyGreen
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
                      if (_findQuery.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Center(
                                  child: AlbumArt(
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
                                      const UserAvatar(radius: 12, fontSize: 10),
                                      const SizedBox(width: 8),
                                      Text(
                                        AuthService
                                                .instance
                                                .currentUser
                                                ?.name ??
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
                                        color: spotifyMuted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _subtitle ?? '',
                                        style: const TextStyle(
                                          color: spotifyMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  Text(
                                    _subtitle ?? 'A collection of music videos picked for you.',
                                    style: const TextStyle(
                                      color: spotifyMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    if (showPlaylistLike)
                                      AnimatedBuilder(
                                        animation:
                                            LikedPlaylistsService.instance,
                                        builder: (context, _) {
                                          final isLiked = LikedPlaylistsService
                                              .instance
                                              .isLiked(currentAlbum.playlistId);
                                          return IconButton(
                                            onPressed: () =>
                                                LikedPlaylistsService.instance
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
                                              color: isLiked
                                                  ? spotifyGreen
                                                  : spotifyMuted,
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
                                        color: spotifyMuted,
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
                                            ? spotifyMuted.withValues(
                                                alpha: 0.4,
                                              )
                                            : spotifyMuted,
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
                                        backgroundColor: spotifyGreen,
                                        foregroundColor: spotifyBlack,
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
                                style: TextStyle(
                                  color: spotifyMuted,
                                  fontSize: 13.5,
                                ),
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
                                  return TrackRow(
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
                            return const TrackSkeletonRow();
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
