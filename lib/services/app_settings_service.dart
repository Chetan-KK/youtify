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

  SwipeQueueDirection _swipeDirection = SwipeQueueDirection.right;
  SwipeQueueDirection get swipeDirection => _swipeDirection;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _swipeDirection = SwipeQueueDirection.fromStorage(
        prefs.getString(_swipeKey),
      );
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
}
