import 'package:flutter/material.dart';

import '../services/app_settings_service.dart';
import '../services/auth_service.dart';
import '../services/favorites_service.dart';
import '../services/update_service.dart';
import '../widgets/spotify_ui.dart';
import '../widgets/update_dialog.dart';
import 'profile_screen.dart';
import 'taste_setup_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: spotifyBlack,
    appBar: AppBar(
      backgroundColor: spotifyBlack,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      title: const Text(
        'Settings',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
    body: AnimatedBuilder(
      animation: Listenable.merge([
        UpdateService.instance,
        AppSettingsService.instance,
      ]),
      builder: (context, _) {
        final update = UpdateService.instance.availableUpdate;
        final swipeDir = AppSettingsService.instance.swipeDirection;
        final crossfadeEnabled = AppSettingsService.instance.crossfadeEnabled;
        final crossfadeSeconds = AppSettingsService.instance.crossfadeSeconds;
        final showLyricsBelowPoster =
            AppSettingsService.instance.showLyricsBelowPoster;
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
                style: TextStyle(color: spotifyMuted, fontSize: 12.5),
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
                style: TextStyle(color: spotifyMuted, fontSize: 12.5),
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
                  color: spotifyGreen,
                  size: 26,
                ),
                title: const Text(
                  'App update',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: spotifyGreen,
                  ),
                ),
                subtitle: Text(
                  'Update available · ${update.displayTag}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: spotifyMuted, fontSize: 12.5),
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
                style: TextStyle(color: spotifyMuted, fontSize: 12.5),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const FeedbackScreen()),
              ),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              secondary: const Icon(
                Icons.blur_linear_rounded,
                color: Colors.white,
                size: 26,
              ),
              activeThumbColor: spotifyGreen,
              title: const Text(
                'Crossfade',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                crossfadeEnabled
                    ? 'Start next song ${crossfadeSeconds}s before the current song ends'
                    : 'Off',
                style: const TextStyle(color: spotifyMuted, fontSize: 12.5),
              ),
              value: crossfadeEnabled,
              onChanged: (val) =>
                  AppSettingsService.instance.setCrossfadeEnabled(val),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(44, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: crossfadeEnabled
                            ? spotifyGreen
                            : Colors.white24,
                        inactiveTrackColor: Colors.white12,
                        thumbColor: crossfadeEnabled
                            ? spotifyGreen
                            : spotifyMuted,
                      ),
                      child: Slider(
                        min: 1,
                        max: 12,
                        divisions: 11,
                        value: crossfadeSeconds.toDouble(),
                        label: '${crossfadeSeconds}s',
                        onChanged: crossfadeEnabled
                            ? (v) => AppSettingsService.instance
                                  .setCrossfadeSeconds(v.round())
                            : null,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '${crossfadeSeconds}s',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: crossfadeEnabled ? Colors.white : spotifyMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              secondary: const Icon(
                Icons.subtitles_outlined,
                color: Colors.white,
                size: 26,
              ),
              activeThumbColor: spotifyGreen,
              title: const Text(
                'Show subtitle below poster',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Display current lyric line above the song title in player',
                style: TextStyle(color: spotifyMuted, fontSize: 12.5),
              ),
              value: showLyricsBelowPoster,
              onChanged: (val) =>
                  AppSettingsService.instance.setShowLyricsBelowPoster(val),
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
                style: const TextStyle(color: spotifyMuted, fontSize: 12.5),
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
    backgroundColor: spotifyBlack,
    appBar: AppBar(
      backgroundColor: spotifySurface,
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
                style: TextStyle(color: spotifyMuted, fontSize: 13.5),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Email ID',
                  labelStyle: const TextStyle(color: spotifyMuted),
                  filled: true,
                  fillColor: spotifySurface,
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
                  labelStyle: const TextStyle(color: spotifyMuted),
                  filled: true,
                  fillColor: spotifySurface,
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
                  backgroundColor: spotifyGreen,
                  foregroundColor: spotifyBlack,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                ),
                child: _sending
                    ? const SpotifyButtonLoader(size: 20, strokeWidth: 2.2)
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
