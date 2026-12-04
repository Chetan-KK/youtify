import 'package:flutter/material.dart';

import '../services/auth_service.dart';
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
  Future<void> _editName(String currentName) async {
    final controller = TextEditingController(text: currentName);
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: spotifySurface,
        title: const Text('Edit display name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Your name',
            hintStyle: TextStyle(color: spotifyMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: FilledButton.styleFrom(
              backgroundColor: spotifyGreen,
              foregroundColor: spotifyBlack,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null || saved.length < 2) return;
    try {
      await AuthService.instance.updateName(saved);
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: AuthService.instance,
    builder: (context, _) {
      final auth = AuthService.instance;
      final user = auth.currentUser;
      final loading = auth.isLoadingProfile;

      return Scaffold(
        backgroundColor: spotifyBlack,
        appBar: AppBar(
          backgroundColor: spotifyBlack,
          title: const Text('Profile'),
          actions: [
            IconButton(
              onPressed: widget.onOpenSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        bottomNavigationBar: widget.bottomMiniPlayer,
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 16),
            if (loading) ...[
              const Center(
                child: SkeletonBox(width: 110, height: 110, radius: 55),
              ),
              const SizedBox(height: 18),
              const Center(child: SkeletonBox(width: 160, height: 24)),
              const SizedBox(height: 10),
              const Center(child: SkeletonBox(width: 210, height: 14)),
            ] else ...[
              Center(
                child: CircleAvatar(
                  radius: 55,
                  backgroundColor: user != null
                      ? spotifyGreen
                      : const Color(0xff333333),
                  child: user != null
                      ? Text(
                          user.initials,
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            color: spotifyBlack,
                          ),
                        )
                      : const Icon(Icons.person, size: 55, color: spotifyMuted),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  user?.name ?? 'Guest listener',
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  user != null
                      ? user.email
                      : 'Sign in to sync your Youtify profile.',
                  style: const TextStyle(color: spotifyMuted, fontSize: 13),
                ),
              ),
              if (user != null) ...[
                const SizedBox(height: 12),
                Center(
                  child: Wrap(
                    spacing: 12,
                    children: [
                      _ProfileBadge(label: '${widget.likedCount} liked'),
                      _ProfileBadge(label: '${widget.recentCount} played'),
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: 24),
            if (user != null) ...[
              Center(
                child: OutlinedButton(
                  onPressed: () => _editName(user.name),
                  child: const Text('Edit profile'),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: OutlinedButton(
                  onPressed: widget.onOpenTaste,
                  child: const Text('Personalize your music'),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () => AuthService.instance.logout(),
                  child: const Text(
                    'Log out',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
              ),
            ] else ...[
              SpotifyPrimaryButton(
                label: 'Create account or log in',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const AccountAccessScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: OutlinedButton(
                  onPressed: widget.onOpenTaste,
                  child: const Text('Personalize your music'),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: spotifySurface,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}
