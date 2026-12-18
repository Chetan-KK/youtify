import 'package:flutter/material.dart';

import '../models/auth_user.dart';
import '../services/auth_service.dart';
import '../services/favorites_service.dart';
import '../services/user_playlists_service.dart';
import '../widgets/media_tiles.dart';
import '../widgets/progressive_artwork.dart';
import '../widgets/spotify_ui.dart';
import 'auth_screens.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({
    super.key,
    required this.likedCount,
    required this.recentCount,
    required this.onOpenSettings,
    required this.onOpenTaste,
    this.bottomMiniPlayer,
  });

  final int likedCount;
  final int recentCount;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenTaste;
  final Widget? bottomMiniPlayer;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  bool _updatingName = false;

  Future<void> _editName(String currentName) async {
    final saved = await showAppTextInputSheet(
      context,
      title: 'Edit display name',
      initialValue: currentName,
      hintText: 'Letters (a-z, A-Z), . and - only',
    );
    if (saved == null) return;
    if (saved.length < 2 || saved.length > 60) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Display name must be 2 to 60 characters.'),
        ),
      );
      return;
    }
    if (!RegExp(r'^[a-zA-Z.-]+$').hasMatch(saved)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Display name can only use a-z, A-Z, . and - (no spaces).',
          ),
        ),
      );
      return;
    }
    setState(() => _updatingName = true);
    try {
      await AuthService.instance.updateName(saved);
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _updatingName = false);
    }
  }

  Future<void> _editAvatar(String? currentUrl) async {
    final saved = await showAppTextInputSheet(
      context,
      title: 'Profile photo link',
      initialValue: currentUrl ?? '',
      hintText: 'https://example.com/photo.jpg',
    );
    if (saved == null) return;
    await _saveAvatar(saved);
  }

  Future<void> _saveAvatar(String avatarUrl) async {
    try {
      await AuthService.instance.updateAvatarUrl(avatarUrl);
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _showEditProfileSheet(AuthUser user) {
    final hasPhoto = user.avatarUrl != null && user.avatarUrl!.isNotEmpty;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('Edit display name'),
              onTap: () {
                Navigator.pop(ctx);
                _editName(user.name);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(
                hasPhoto ? 'Change profile photo' : 'Add profile photo',
              ),
              subtitle: const Text(
                'Use an image link',
                style: TextStyle(color: spotifyMuted, fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _editAvatar(user.avatarUrl);
              },
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text(
                  'Remove profile photo',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _saveAvatar('');
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showMoreSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xff282828),
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Personalize your music'),
              onTap: () {
                Navigator.pop(ctx);
                widget.onOpenTaste();
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.redAccent),
              title: const Text(
                'Log out',
                style: TextStyle(color: Colors.redAccent),
              ),
              onTap: () {
                Navigator.pop(ctx);
                AuthService.instance.logout();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      AuthService.instance,
      FavoritesService.instance,
      UserPlaylistsService.instance,
    ]),
    builder: (context, _) {
      final auth = AuthService.instance;
      final user = auth.currentUser;
      final loading = auth.isLoadingProfile;
      final listens = user?.playedCount ?? widget.recentCount;
      final likedCount = FavoritesService.instance.ids.isNotEmpty
          ? FavoritesService.instance.ids.length
          : widget.likedCount;
      final userPlaylists = UserPlaylistsService.instance.items;

      return Scaffold(
        backgroundColor: spotifyBlack,
        bottomNavigationBar: widget.bottomMiniPlayer,
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xff9e3c1b),
                      Color(0xff522010),
                      spotifyBlack,
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                        child: IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back, size: 24),
                        ),
                      ),
                      if (loading)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(18, 6, 18, 22),
                          child: Row(
                            children: [
                              SkeletonBox(width: 96, height: 96, radius: 48),
                              SizedBox(width: 18),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SkeletonBox(width: 160, height: 24),
                                  SizedBox(height: 10),
                                  SkeletonBox(width: 140, height: 14),
                                ],
                              ),
                            ],
                          ),
                        )
                      else ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
                          child: Row(
                            children: [
                              UserAvatar(
                                radius: 48,
                                fontSize: 32,
                                onTap: user != null
                                    ? () => _editAvatar(user.avatarUrl)
                                    : null,
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_updatingName)
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        child: SkeletonBox(
                                          width: 160,
                                          height: 24,
                                        ),
                                      )
                                    else
                                      Text(
                                        user?.name ?? 'Guest listener',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    Text.rich(
                                      TextSpan(
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          color: Colors.white70,
                                        ),
                                        children: [
                                          TextSpan(
                                            text: '$listens ',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                          TextSpan(
                                            text: listens == 1
                                                ? 'listen'
                                                : 'listens',
                                          ),
                                          const TextSpan(text: ' · '),
                                          TextSpan(
                                            text: '$likedCount ',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                          TextSpan(
                                            text: likedCount == 1
                                                ? 'liked song'
                                                : 'liked songs',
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
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                          child: user != null
                              ? Row(
                                  children: [
                                    OutlinedButton(
                                      onPressed: () =>
                                          _showEditProfileSheet(user),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: const BorderSide(
                                          color: Colors.white38,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 8,
                                        ),
                                        minimumSize: Size.zero,
                                        shape: const StadiumBorder(),
                                      ),
                                      child: const Text(
                                        'Edit',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    IconButton(
                                      onPressed: widget.onOpenSettings,
                                      icon: const Icon(
                                        Icons.settings_outlined,
                                        color: spotifyMuted,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: _showMoreSheet,
                                      icon: const Icon(
                                        Icons.more_vert,
                                        color: spotifyMuted,
                                      ),
                                    ),
                                  ],
                                )
                              : SpotifyPrimaryButton(
                                  label: 'Create account or log in',
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const AccountAccessScreen(),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (user != null) ...[
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(18, 12, 18, 8),
                  child: Text(
                    'Playlists',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              if (userPlaylists.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(18, 8, 18, 24),
                    child: Text(
                      'No playlists yet.',
                      style: TextStyle(color: spotifyMuted, fontSize: 13),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 120),
                  sliver: SliverList.builder(
                    itemCount: userPlaylists.length,
                    itemBuilder: (context, i) {
                      final pl = userPlaylists[i];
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
                                  )
                                : Container(
                                    color: const Color(0xff282828),
                                    child: const Icon(
                                      Icons.queue_music,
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
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${pl.isPublic ? 'Public' : 'Private'} · ${pl.tracks.length} ${pl.tracks.length == 1 ? 'song' : 'songs'}',
                          style: const TextStyle(
                            color: spotifyMuted,
                            fontSize: 12,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}
