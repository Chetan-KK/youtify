# Contributing to Youtify

Thank you for your interest in contributing to **Youtify**! Follow the steps below to set up the project locally, test your changes, and open a pull request.

## Prerequisites

- **Flutter SDK** (`stable` channel, Dart 3.10+)
- **Java 17** and **Android SDK** (for building/running on Android)
- **YouTube Data API v3 Key** (from Google Cloud Console) for live search and full playlist loading

## Local Setup

1. **Fork and clone** the repository:
   ```bash
   git clone https://github.com/<your-username>/youtify.git
   cd youtify
   ```

2. **Create a `.env` file** in the project root (never commit this file — it is already in `.gitignore`):
   ```env
   YOUTUBE_API_KEY=your_youtube_data_api_v3_key
   AUTH_API_URL=https://youtify-server.vercel.app
   ```

3. **Install dependencies** and run the app:
   ```bash
   flutter pub get
   flutter run
   ```

## Project Structure

- `lib/main.dart` — App shell, Home, Search, Library, Settings, and playlist/collection views.
- `lib/screens/` — Full-screen player (`player_screen.dart`), auth, and profile screens.
- `lib/services/` — Playback (`player_service.dart`), auth, favorites, recent searches, and artwork color extraction.
- `lib/widgets/` — Reusable UI components (`progressive_artwork.dart`, `spotify_ui.dart`).
- `android/` — Android native foreground media service (`MediaKeepAliveService.kt`) and `MainActivity.kt`.
- `.github/workflows/` — GitHub Actions CI for building split release APKs.

## Code Quality & Pull Request Guidelines

Before opening a pull request, please make sure:

1. **Format & analyze Dart code**:
   ```bash
   dart format lib/
   dart analyze lib/
   ```
   Ensure there are **0 errors** and **0 warnings**.
2. **Keep secrets out of Git**: Never commit `.env`, API keys, keystores (`.jks`), `key.properties`, or built `.apk`/`.aab` binaries.
3. **Keep UI consistent**: Prefer skeleton loaders for async loading states and reuse existing widgets in `lib/widgets/`.
4. **Test your changes** on a real Android device or emulator (especially playback, queue, and background notification controls if touching `player_service.dart` or Kotlin files).
5. **Write a clear PR description** explaining what changed and why.
