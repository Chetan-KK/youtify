import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/media_models.dart';
import '../screens/room_screen.dart';
import '../services/auth_service.dart';
import '../services/favorites_service.dart';
import '../services/user_playlists_service.dart';
import 'progressive_artwork.dart';
import 'spotify_ui.dart';

Future<void> showAddToPlaylistSheet(BuildContext context, Video video) async {
  final messenger = ScaffoldMessenger.of(context);
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: const Color(0xff1e1e1e),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _AddToPlaylistSheet(video: video, messenger: messenger),
  );
}

class _AddToPlaylistSheet extends StatefulWidget {
  const _AddToPlaylistSheet({required this.video, required this.messenger});
  final Video video;
  final ScaffoldMessengerState messenger;

  @override
  State<_AddToPlaylistSheet> createState() => _AddToPlaylistSheetState();
}

class _AddToPlaylistSheetState extends State<_AddToPlaylistSheet> {
  final _searchController = TextEditingController();
  var _searchQuery = '';
  String? _pendingTargetId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.72;
    final availableHeight = (maxSheetHeight - bottomInset).clamp(
      240.0,
      maxSheetHeight,
    );

    return AnimatedBuilder(
      animation: Listenable.merge([
        UserPlaylistsService.instance,
        FavoritesService.instance,
      ]),
      builder: (context, _) {
        final allPlaylists = UserPlaylistsService.instance.items;
        final filtered = _searchQuery.isEmpty
            ? allPlaylists
            : allPlaylists
                  .where(
                    (p) => p.name.toLowerCase().contains(
                      _searchQuery.toLowerCase(),
                    ),
                  )
                  .toList();
        final isLiked = FavoritesService.instance.isFavorite(widget.video.id);

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: SizedBox(
              height: availableHeight,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Add to playlist',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final created = await showCreatePlaylistSheet(
                              context,
                              initialTrack: widget.video,
                            );
                            if (created != null && context.mounted) {
                              Navigator.pop(context);
                              widget.messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Added "${widget.video.title}" to "${created.name}"',
                                    ),
                                  ),
                                );
                            }
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: spotifyGreen,
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text(
                            'New playlist',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xff2c2c2c),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim()),
                        textAlignVertical: TextAlignVertical.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Find playlist',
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
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        if (_searchQuery.isEmpty ||
                            'liked songs'.contains(_searchQuery.toLowerCase()))
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 4,
                            ),
                            leading: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xff450af5),
                                    Color(0xffc4efd9),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: const Icon(
                                Icons.favorite,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            title: const Text(
                              'Liked Songs',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              '${FavoritesService.instance.items.length} songs',
                              style: const TextStyle(
                                color: spotifyMuted,
                                fontSize: 12,
                              ),
                            ),
                            trailing: _pendingTargetId == '__liked__'
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: spotifyGreen,
                                    ),
                                  )
                                : Icon(
                                    isLiked
                                        ? Icons.check_circle
                                        : Icons.add_circle_outline,
                                    color: isLiked
                                        ? spotifyGreen
                                        : spotifyMuted,
                                  ),
                            onTap: _pendingTargetId != null
                                ? null
                                : () async {
                                    setState(
                                      () => _pendingTargetId = '__liked__',
                                    );
                                    await FavoritesService.instance.toggle(
                                      widget.video,
                                    );
                                    if (!mounted) return;
                                    Navigator.pop(this.context);
                                    widget.messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isLiked
                                                ? 'Removed from Liked Songs'
                                                : 'Added "${widget.video.title}" to Liked Songs',
                                          ),
                                        ),
                                      );
                                  },
                          ),
                        if (UserPlaylistsService.instance.isLoading)
                          ...List.generate(
                            3,
                            (_) => const _PlaylistRowSkeleton(),
                          )
                        else if (filtered.isEmpty && allPlaylists.isEmpty)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(24, 28, 24, 16),
                            child: Text(
                              'No custom playlists yet. Tap "New playlist" at the top right to create one.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: spotifyMuted,
                                fontSize: 13,
                              ),
                            ),
                          )
                        else if (filtered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(24, 24, 24, 16),
                            child: Text(
                              'No matching playlists found.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: spotifyMuted,
                                fontSize: 13,
                              ),
                            ),
                          )
                        else
                          ...filtered.map((pl) {
                            final inPlaylist = pl.tracks.any(
                              (t) => t.id == widget.video.id,
                            );
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 4,
                              ),
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: pl.coverUrl != null
                                      ? ProgressiveArtwork(
                                          url: pl.coverUrl!,
                                          width: 48,
                                          height: 48,
                                          loadHd: false,
                                          fallbackIconSize: 22,
                                        )
                                      : Container(
                                          color: const Color(0xff2d2d2d),
                                          child: const Icon(
                                            Icons.music_note,
                                            color: spotifyMuted,
                                          ),
                                        ),
                                ),
                              ),
                              title: Text(
                                pl.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                '${pl.isPublic ? 'Public' : 'Private'} · ${pl.tracks.length} songs',
                                style: const TextStyle(
                                  color: spotifyMuted,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: _pendingTargetId == pl.id
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: spotifyGreen,
                                      ),
                                    )
                                  : Icon(
                                      inPlaylist
                                          ? Icons.check_circle
                                          : Icons.add_circle_outline,
                                      color: inPlaylist
                                          ? spotifyGreen
                                          : spotifyMuted,
                                    ),
                              onTap: _pendingTargetId != null
                                  ? null
                                  : () async {
                                      setState(() => _pendingTargetId = pl.id);
                                      if (inPlaylist) {
                                        await UserPlaylistsService.instance
                                            .removeTrack(
                                              pl.id,
                                              widget.video.id,
                                            );
                                      } else {
                                        await UserPlaylistsService.instance
                                            .addTrack(pl.id, widget.video);
                                      }
                                      if (!mounted) return;
                                      Navigator.pop(this.context);
                                      widget.messenger
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              inPlaylist
                                                  ? 'Removed from "${pl.name}"'
                                                  : 'Added "${widget.video.title}" to "${pl.name}"',
                                            ),
                                          ),
                                        );
                                    },
                            );
                          }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<UserPlaylist?> showCreatePlaylistSheet(
  BuildContext context, {
  Video? initialTrack,
}) => showModalBottomSheet<UserPlaylist?>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: const Color(0xff1e1e1e),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
  ),
  builder: (_) => _CreatePlaylistSheet(initialTrack: initialTrack),
);

class _CreatePlaylistSheet extends StatefulWidget {
  const _CreatePlaylistSheet({this.initialTrack});
  final Video? initialTrack;

  @override
  State<_CreatePlaylistSheet> createState() => _CreatePlaylistSheetState();
}

class _CreatePlaylistSheetState extends State<_CreatePlaylistSheet> {
  final _nameController = TextEditingController();
  var _isPublic = false;
  var _creating = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isAuthenticated = AuthService.instance.isAuthenticated;
    final effectivePublic = isAuthenticated && _isPublic;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Give your playlist a name',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _nameController,
            autofocus: true,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(
              hintText: 'My Playlist #1',
              hintStyle: TextStyle(color: Colors.white38),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.white38),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: spotifyGreen, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: spotifyGreen,
            secondary: Icon(
              effectivePublic ? Icons.public : Icons.lock_outline,
              color: effectivePublic ? spotifyGreen : spotifyMuted,
            ),
            title: Text(
              effectivePublic ? 'Public playlist' : 'Private playlist',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: isAuthenticated ? Colors.white : spotifyMuted,
              ),
            ),
            subtitle: Text(
              !isAuthenticated
                  ? 'Log in to create public playlists'
                  : effectivePublic
                  ? 'Anyone can view this playlist'
                  : 'Only you can view this playlist',
              style: const TextStyle(color: spotifyMuted, fontSize: 12),
            ),
            value: effectivePublic,
            onChanged: isAuthenticated
                ? (val) => setState(() => _isPublic = val)
                : null,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _creating ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _creating
                      ? null
                      : () async {
                          final name = _nameController.text.trim();
                          if (name.isEmpty) return;
                          setState(() => _creating = true);
                          final created = await UserPlaylistsService.instance
                              .createPlaylist(
                                name,
                                isPublic: effectivePublic,
                                initialTrack: widget.initialTrack,
                              );
                          if (context.mounted) Navigator.pop(context, created);
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: spotifyGreen,
                    foregroundColor: spotifyBlack,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const StadiumBorder(),
                  ),
                  child: _creating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: spotifyBlack,
                          ),
                        )
                      : const Text(
                          'Create',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                ),
              ),
            ],
          ),
          if (widget.initialTrack == null) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _creating
                  ? null
                  : () async {
                      final rootNavigator = Navigator.of(
                        context,
                        rootNavigator: true,
                      );
                      final messenger = ScaffoldMessenger.of(context);
                      Navigator.pop(context);
                      final imported = await showImportSpotifyPlaylistSheet(
                        rootNavigator.context,
                      );
                      if (imported != null) {
                        messenger
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                'Imported ${imported.tracks.length} songs into "${imported.name}"',
                              ),
                            ),
                          );
                      }
                    },
              icon: const Icon(Icons.link, size: 18, color: spotifyGreen),
              label: const Text(
                'Or import from Spotify playlist',
                style: TextStyle(
                  color: spotifyGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<UserPlaylist?> showImportSpotifyPlaylistSheet(
  BuildContext context, {
  String? initialUrl,
  bool showPreview = false,
}) => showModalBottomSheet<UserPlaylist?>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: const Color(0xff1e1e1e),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
  ),
  builder: (_) => _ImportSpotifyPlaylistSheet(
    initialUrl: initialUrl,
    showPreview: showPreview,
  ),
);

class _SpotifyPreviewInfo {
  const _SpotifyPreviewInfo({
    required this.name,
    required this.ownerName,
    required this.trackCount,
    this.coverUrl,
  });

  final String name;
  final String ownerName;
  final int trackCount;
  final String? coverUrl;
}

class _ImportSpotifyPlaylistSheet extends StatefulWidget {
  const _ImportSpotifyPlaylistSheet({
    this.initialUrl,
    this.showPreview = false,
  });

  final String? initialUrl;
  final bool showPreview;

  @override
  State<_ImportSpotifyPlaylistSheet> createState() =>
      _ImportSpotifyPlaylistSheetState();
}

class _ImportSpotifyPlaylistSheetState
    extends State<_ImportSpotifyPlaylistSheet> {
  final _urlController = TextEditingController();
  var _loadingPreview = false;
  _SpotifyPreviewInfo? _preview;
  var _importing = false;
  double _progress = 0;
  String _statusLabel = 'Matching songs on YouTube...';
  String _currentSong = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialUrl?.trim();
    if (initial != null && initial.isNotEmpty) {
      _urlController.text = initial;
      if (widget.showPreview) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadPreview();
        });
      }
    }
  }

  Future<void> _loadPreview() async {
    final rawUrl = _urlController.text.trim();
    final base = AuthService.instance.apiBaseUrl;
    if (rawUrl.isEmpty || base.isEmpty) return;
    setState(() {
      _loadingPreview = true;
      _error = null;
    });
    try {
      final response = await http
          .post(
            Uri.parse('$base/youtube/spotify-preview'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'url': rawUrl}),
          )
          .timeout(const Duration(seconds: 12));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(
          (data['error'] as String?) ?? 'Could not load playlist info.',
        );
      }
      if (!mounted) return;
      setState(() {
        _preview = _SpotifyPreviewInfo(
          name: (data['name'] as String?) ?? 'Spotify Playlist',
          ownerName: (data['ownerName'] as String?) ?? '',
          trackCount: (data['trackCount'] as num?)?.toInt() ?? 0,
          coverUrl: data['coverUrl'] as String?,
        );
        _loadingPreview = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loadingPreview = false;
      });
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty) {
      setState(() => _error = 'Please paste a public Spotify playlist URL.');
      return;
    }
    final base = AuthService.instance.apiBaseUrl;
    if (base.isEmpty) {
      setState(() => _error = 'Server URL is not configured.');
      return;
    }

    setState(() {
      _importing = true;
      _progress = 0;
      _statusLabel = 'Fetching Spotify playlist...';
      _currentSong = '';
      _error = null;
    });

    final client = http.Client();
    try {
      final request = http.Request(
        'POST',
        Uri.parse('$base/youtube/import-spotify'),
      )
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'url': rawUrl, 'stream': true});

      final streamed = await client.send(request).timeout(
        const Duration(minutes: 30),
      );
      if (streamed.statusCode != 200) {
        final body = await streamed.stream.bytesToString();
        String? serverErr;
        try {
          final decoded = jsonDecode(body);
          if (decoded is Map<String, dynamic>) {
            serverErr = decoded['error'] as String?;
          }
        } catch (_) {}
        throw Exception(
          serverErr ?? 'Import failed (${streamed.statusCode}).',
        );
      }

      List<Video> tracks = const [];
      String playlistName = 'Spotify Import';

      await for (final line in streamed.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (line.trim().isEmpty) continue;
        final event = jsonDecode(line) as Map<String, dynamic>;
        final type = event['type'] as String?;
        if (type == 'meta') {
          if (mounted) {
            setState(() {
              _statusLabel = 'Matching songs on YouTube...';
            });
          }
        } else if (type == 'progress') {
          final current = (event['current'] as num?)?.toInt() ?? 0;
          final total = (event['total'] as num?)?.toInt() ?? 1;
          final songTitle = (event['songTitle'] as String?) ?? '';
          if (mounted) {
            setState(() {
              _progress = (current / (total > 0 ? total : 1)).clamp(0.0, 1.0);
              _statusLabel = 'Matching songs ($current/$total)';
              _currentSong = songTitle;
            });
          }
        } else if (type == 'error') {
          throw Exception(
            (event['error'] as String?) ?? 'Failed to import Spotify playlist.',
          );
        } else if (type == 'done') {
          playlistName =
              (event['name'] as String?)?.trim() ?? 'Spotify Import';
          tracks = (event['tracks'] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(Video.fromJson)
              .where((v) => v.id.isNotEmpty)
              .toList();
        }
      }

      if (tracks.isEmpty) {
        throw Exception('No matching songs found on YouTube.');
      }

      if (mounted) {
        setState(() {
          _progress = 1.0;
          _statusLabel = 'Saving playlist...';
          _currentSong = '';
        });
      }

      final created = await UserPlaylistsService.instance
          .createPlaylistWithTracks(
            playlistName,
            tracks: tracks,
            isPublic: false,
            onBatchProgress: (saved, total) {
              if (mounted) {
                setState(() {
                  _statusLabel = 'Saving songs ($saved/$total)...';
                });
              }
            },
          );

      if (mounted) Navigator.pop(context, created);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _importing = false;
        });
      }
    } finally {
      client.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final pct = (_progress * 100).round();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Import from Spotify',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Paste a public Spotify playlist, album, or artist link. We will match the nearest songs on YouTube into a new private playlist.',
            textAlign: TextAlign.center,
            style: TextStyle(color: spotifyMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          if (widget.showPreview) ...[
            if (_loadingPreview)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: spotifyGreen,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Loading playlist info...',
                      style: TextStyle(color: spotifyMuted, fontSize: 13),
                    ),
                  ],
                ),
              )
            else if (_preview != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xff282828),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _preview!.coverUrl != null &&
                              _preview!.coverUrl!.isNotEmpty
                          ? Image.network(
                              _preview!.coverUrl!,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 60,
                                height: 60,
                                color: spotifySurface,
                                child: const Icon(
                                  Icons.queue_music,
                                  color: spotifyGreen,
                                ),
                              ),
                            )
                          : Container(
                              width: 60,
                              height: 60,
                              color: spotifySurface,
                              child: const Icon(
                                Icons.queue_music,
                                color: spotifyGreen,
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _preview!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (_preview!.trackCount > 0)
                                _preview!.trackCount >= 100
                                    ? '100+ songs'
                                    : '${_preview!.trackCount} songs',
                              if (_preview!.ownerName.isNotEmpty)
                                _preview!.ownerName,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: spotifyMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ] else
            TextField(
              controller: _urlController,
              autofocus: true,
              enabled: !_importing,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                hintText: 'https://open.spotify.com/playlist/...',
                hintStyle: TextStyle(color: Colors.white38),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.white38),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: spotifyGreen, width: 2),
                ),
              ),
              onSubmitted: (_) => _importing ? null : _import(),
            ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12.5),
              textAlign: TextAlign.center,
            ),
          ],
          if (_importing) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _statusLabel,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$pct%',
                  style: const TextStyle(
                    color: spotifyGreen,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                minHeight: 5,
                backgroundColor: Colors.white12,
                color: spotifyGreen,
              ),
            ),
            if (_currentSong.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                _currentSong.replaceAll(RegExp(r'\s+'), ' ').trim(),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: spotifyMuted, fontSize: 11.5),
              ),
            ],
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _importing ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(widget.showPreview ? 'Close' : 'Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: (_importing ||
                          _loadingPreview ||
                          (widget.showPreview && _preview == null))
                      ? null
                      : _import,
                  style: FilledButton.styleFrom(
                    backgroundColor: spotifyGreen,
                    foregroundColor: spotifyBlack,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Import',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showPlaylistSettingsSheet(
  BuildContext context,
  UserPlaylist playlist,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: const Color(0xff242424),
    showDragHandle: true,
    builder: (ctx) => AnimatedBuilder(
      animation: Listenable.merge([
        UserPlaylistsService.instance,
        AuthService.instance,
      ]),
      builder: (ctx, _) {
        final current =
            UserPlaylistsService.instance.byId(playlist.id) ?? playlist;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: current.coverUrl != null
                            ? ProgressiveArtwork(
                                url: current.coverUrl!,
                                width: 48,
                                height: 48,
                                loadHd: false,
                                fallbackIconSize: 22,
                              )
                            : Container(
                                color: const Color(0xff2d2d2d),
                                child: const Icon(
                                  Icons.queue_music,
                                  color: spotifyMuted,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            current.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            '${current.isPublic ? 'Public' : 'Private'} · ${current.tracks.length} songs',
                            style: const TextStyle(
                              color: spotifyMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Color(0xff333333)),
              ListTile(
                enabled: AuthService.instance.isAuthenticated &&
                    current.tracks.isNotEmpty,
                leading: const Icon(Icons.meeting_room_outlined),
                title: const Text('Start in a room'),
                subtitle: !AuthService.instance.isAuthenticated
                    ? const Text(
                        'Log in to start a room',
                        style: TextStyle(color: spotifyMuted, fontSize: 12),
                      )
                    : current.tracks.isEmpty
                    ? const Text(
                        'Add at least one song first',
                        style: TextStyle(color: spotifyMuted, fontSize: 12),
                      )
                    : null,
                onTap: !AuthService.instance.isAuthenticated ||
                        current.tracks.isEmpty
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        startListeningRoom(
                          context,
                          title: current.name,
                          tracks: current.tracks,
                        );
                      },
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Rename playlist'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final updated = await showAppTextInputSheet(
                    context,
                    title: 'Rename playlist',
                    initialValue: current.name,
                    hintText: 'Playlist name',
                  );
                  if (updated != null && updated.isNotEmpty) {
                    await UserPlaylistsService.instance.updatePlaylist(
                      current.id,
                      name: updated,
                    );
                  }
                },
              ),
              if (current.tracks.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.playlist_remove),
                  title: const Text('Remove songs'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showRemoveSongsSheet(context, current);
                  },
                ),
              ListTile(
                enabled:
                    current.isPublic || AuthService.instance.isAuthenticated,
                leading: Icon(
                  current.isPublic ? Icons.lock_outline : Icons.public,
                ),
                title: Text(current.isPublic ? 'Make private' : 'Make public'),
                subtitle: !current.isPublic &&
                        !AuthService.instance.isAuthenticated
                    ? const Text(
                        'Log in to make playlists public',
                        style: TextStyle(color: spotifyMuted, fontSize: 12),
                      )
                    : null,
                onTap: !current.isPublic &&
                        !AuthService.instance.isAuthenticated
                    ? null
                    : () async {
                        final nextPublic = !current.isPublic;
                        await UserPlaylistsService.instance.updatePlaylist(
                          current.id,
                          isPublic: nextPublic,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        messenger
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                '"${current.name}" is now ${nextPublic ? 'public' : 'private'}.',
                              ),
                            ),
                          );
                      },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: Colors.redAccent,
                ),
                title: const Text(
                  'Delete playlist',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final confirm = await showAppConfirmSheet(
                    context,
                    title: 'Delete playlist?',
                    message:
                        'Are you sure you want to delete "${current.name}"? This cannot be undone.',
                    confirmLabel: 'Delete',
                    destructive: true,
                  );
                  if (confirm) {
                    await UserPlaylistsService.instance.deletePlaylist(
                      current.id,
                    );
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(content: Text('Deleted "${current.name}".')),
                      );
                  }
                },
              ),
            ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> _showRemoveSongsSheet(
  BuildContext context,
  UserPlaylist playlist,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: const Color(0xff1e1e1e),
    showDragHandle: true,
    builder: (ctx) => AnimatedBuilder(
      animation: UserPlaylistsService.instance,
      builder: (ctx, _) {
        final current =
            UserPlaylistsService.instance.byId(playlist.id) ?? playlist;
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.6,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Remove songs from ${current.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Color(0xff333333), height: 1),
                if (current.tracks.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Text(
                        'No songs in this playlist',
                        style: TextStyle(color: spotifyMuted, fontSize: 13),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      itemCount: current.tracks.length,
                      itemBuilder: (ctx, i) {
                        final track = current.tracks[i];
                        return ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: ProgressiveArtwork(
                              url: track.resolvedArtworkUrl,
                              width: 44,
                              height: 44,
                              loadHd: false,
                            ),
                          ),
                          title: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: spotifyMuted,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              color: Colors.redAccent,
                            ),
                            onPressed: () async {
                              await UserPlaylistsService.instance.removeTrack(
                                current.id,
                                track.id,
                              );
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Removed "${track.title}" from "${current.name}"',
                                    ),
                                  ),
                                );
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _PlaylistRowSkeleton extends StatefulWidget {
  const _PlaylistRowSkeleton();

  @override
  State<_PlaylistRowSkeleton> createState() => _PlaylistRowSkeletonState();
}

class _PlaylistRowSkeletonState extends State<_PlaylistRowSkeleton>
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
    builder: (context, _) {
      final color = Color.lerp(
        const Color(0xff262626),
        const Color(0xff383838),
        _controller.value,
      );
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 150,
                    height: 13,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 90,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ],
        ),
      );
    },
  );
}
