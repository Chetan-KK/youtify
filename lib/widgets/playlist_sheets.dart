import 'package:flutter/material.dart';

import '../models/media_models.dart';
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
      animation: UserPlaylistsService.instance,
      builder: (ctx, _) {
        final current =
            UserPlaylistsService.instance.byId(playlist.id) ?? playlist;
        return SafeArea(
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
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Rename playlist'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final updated = await showDialog<String>(
                    context: context,
                    builder: (_) =>
                        _RenamePlaylistDialog(initialName: current.name),
                  );
                  if (updated != null && updated.isNotEmpty) {
                    await UserPlaylistsService.instance.updatePlaylist(
                      current.id,
                      name: updated,
                    );
                  }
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
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (dlgCtx) => AlertDialog(
                      backgroundColor: const Color(0xff282828),
                      title: const Text('Delete playlist?'),
                      content: Text(
                        'Are you sure you want to delete "${current.name}"? This cannot be undone.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dlgCtx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dlgCtx, true),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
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
        );
      },
    ),
  );
}

class _RenamePlaylistDialog extends StatefulWidget {
  const _RenamePlaylistDialog({required this.initialName});
  final String initialName;

  @override
  State<_RenamePlaylistDialog> createState() => _RenamePlaylistDialogState();
}

class _RenamePlaylistDialogState extends State<_RenamePlaylistDialog> {
  late final _controller = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xff282828),
    title: const Text('Rename playlist'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      decoration: const InputDecoration(hintText: 'Playlist name'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text.trim()),
        style: FilledButton.styleFrom(
          backgroundColor: spotifyGreen,
          foregroundColor: spotifyBlack,
        ),
        child: const Text('Save'),
      ),
    ],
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
