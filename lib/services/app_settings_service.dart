import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SwipeQueueDirection {
  right('Right'),
  left('Left'),
  both('Both');

  const SwipeQueueDirection(this.label);
  final String label;

  static SwipeQueueDirection fromStorage(String? value) {
    switch (value) {
      case 'left':
        return SwipeQueueDirection.left;
      case 'both':
        return SwipeQueueDirection.both;
      case 'right':
      default:
        return SwipeQueueDirection.right;
    }
  }
}

class AppSettingsService extends ChangeNotifier {
  AppSettingsService._();
  static final instance = AppSettingsService._();

  static const _swipeKey = 'youtify_swipe_queue_direction';
  static const _crossfadeEnabledKey = 'youtify_crossfade_enabled';
  static const _crossfadeSecondsKey = 'youtify_crossfade_seconds';
  static const _showLyricsBelowPosterKey = 'youtify_show_lyrics_below_poster';

  SwipeQueueDirection _swipeDirection = SwipeQueueDirection.right;
  bool _crossfadeEnabled = false;
  int _crossfadeSeconds = 5;
  bool _showLyricsBelowPoster = false;

  SwipeQueueDirection get swipeDirection => _swipeDirection;
  bool get crossfadeEnabled => _crossfadeEnabled;
  int get crossfadeSeconds => _crossfadeSeconds;
  bool get showLyricsBelowPoster => _showLyricsBelowPoster;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _swipeDirection = SwipeQueueDirection.fromStorage(
        prefs.getString(_swipeKey),
      );
      _crossfadeEnabled = prefs.getBool(_crossfadeEnabledKey) ?? false;
      _crossfadeSeconds =
          (prefs.getInt(_crossfadeSecondsKey) ?? 5).clamp(1, 12);
      _showLyricsBelowPoster =
          prefs.getBool(_showLyricsBelowPosterKey) ?? false;
    } catch (_) {}
  }

  Future<void> setSwipeDirection(SwipeQueueDirection direction) async {
    if (_swipeDirection == direction) return;
    _swipeDirection = direction;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_swipeKey, direction.name);
    } catch (_) {}
  }

  Future<void> setCrossfadeEnabled(bool enabled) async {
    if (_crossfadeEnabled == enabled) return;
    _crossfadeEnabled = enabled;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_crossfadeEnabledKey, enabled);
    } catch (_) {}
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    final clamped = seconds.clamp(1, 12);
    if (_crossfadeSeconds == clamped) return;
    _crossfadeSeconds = clamped;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_crossfadeSecondsKey, clamped);
    } catch (_) {}
  }

  Future<void> setShowLyricsBelowPoster(bool show) async {
    if (_showLyricsBelowPoster == show) return;
    _showLyricsBelowPoster = show;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_showLyricsBelowPosterKey, show);
    } catch (_) {}
  }
}
