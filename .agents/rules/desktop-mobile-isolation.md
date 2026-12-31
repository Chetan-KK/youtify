---
trigger: always_on
---

# Desktop vs Mobile Isolation Rule

When implementing, refactoring, or fixing features for **Desktop** (Linux, Windows, macOS):

1. **Never break or regress Mobile (Android / iOS):**
   - Keep all existing mobile layouts, navigation, gestures, bottom sheets, mini-player, and Android native behavior (`MediaKeepAliveService.kt`, `MainActivity.kt`, `just_audio_background`, Firebase Messaging, share intents) untouched unless explicitly asked to change mobile.
2. **Isolate Desktop-specific UI and behavior:**
   - Gate desktop-only UI (e.g., wide-screen sidebar/rail, desktop player bar, window controls, keyboard shortcuts, hover states, right-click context menus) behind explicit desktop/responsive checks (`Platform` / `defaultTargetPlatform` for Linux/Windows/macOS or width breakpoints that already separate wide desktop from mobile).
   - Put larger desktop-specific widgets or platform adapters in dedicated files (e.g., `lib/widgets/desktop_*.dart` or `lib/screens/desktop_*.dart`) rather than complicating mobile widget trees.
3. **Isolate Desktop-specific services & plugins:**
   - Guard desktop-only or mobile-only plugin calls (`just_audio_media_kit`, `youtube_explode_dart` desktop stream extraction, `JustAudioBackground`, `MethodChannel('youtify/bg_service')`, `MethodChannel('youtify/share')`, `firebase_core`, `firebase_messaging`) behind platform checks so neither platform throws `MissingPluginException` or changes the other's runtime behavior.
4. **Verify both before finishing:**
   - Run `flutter analyze` across the whole project after edits and ensure mobile code paths remain intact.
