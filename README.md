<div align="center">

<img src="assets/logo.png" alt="Youtify Logo" width="110" height="110" />

# Youtify

**Stream YouTube music with a clean, ad-free Spotify-inspired experience — complete with background playback, playlist imports, and live listening rooms.**

[![Latest Release](https://img.shields.io/github/v/release/Chetan-KK/youtify?style=for-the-badge&color=1ED760&labelColor=121212&logo=github)](https://github.com/Chetan-KK/youtify/releases/latest)
[![Platform](https://img.shields.io/badge/Platform-Android%20%E2%80%A2%20Linux%20%E2%80%A2%20Windows-1ED760?style=for-the-badge&labelColor=121212)](https://github.com/Chetan-KK/youtify/releases/latest)
[![Built With Flutter](https://img.shields.io/badge/Flutter-Dart-02569B?style=for-the-badge&logo=flutter&logoColor=white&labelColor=121212)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-1ED760?style=for-the-badge&labelColor=121212)](LICENSE)
[![Zero Ads](https://img.shields.io/badge/Ads-0%25%20Ad--Free-1ED760?style=for-the-badge&labelColor=121212)](#-why-youtify)

<br />

<a href="https://github.com/Chetan-KK/youtify/releases/latest">
  <img src="https://img.shields.io/badge/Download_APK-Android-1ED760?style=for-the-badge&logo=android&logoColor=121212" height="42" alt="Download Android APK" />
</a>
<a href="https://github.com/Chetan-KK/youtify/releases/latest">
  <img src="https://img.shields.io/badge/Download_.DEB-Linux-1ED760?style=for-the-badge&logo=linux&logoColor=121212" height="42" alt="Download Linux .deb" />
</a>
<a href="https://github.com/Chetan-KK/youtify/releases/latest">
  <img src="https://img.shields.io/badge/Download_.EXE-Windows-1ED760?style=for-the-badge&logo=windows&logoColor=121212" height="42" alt="Download Windows .exe" />
</a>

*No subscriptions. No interruptions. Just your music.*

</div>

---

## Why Youtify?

Tired of unskippable ads, playback stopping the moment you lock your phone, or paying monthly just to listen in the background? **Youtify** brings the music catalog of YouTube into a fast, dark-themed, distraction-free player built for everyday listening.

| Feature | Standard Free Streaming | Youtify |
| :--- | :---: | :---: |
| **Ad-Free Listening** | Pre-roll & mid-roll ads | **100% Ad-Free** |
| **Background & Lock-Screen Audio** | Paywalled | **Built-in & Free** |
| **Import Playlists** | Manual | **Import Spotify & YouTube playlists** |
| **Live Listening Rooms (Jam)** | Limited / Paid | **Sync & listen with friends** |
| **Custom Playlists & Sync** | Basic | **Public/Private + Cloud Sync** |
| **Gesture Queueing** | Tap menus only | **Swipe any track to queue** |

---

## Features at a Glance

- **Zero Ads, Zero Interruptions** — Stream tracks seamlessly without video or audio ads breaking your flow.
- **Background & Lock-Screen Playback** — Keep music playing when you switch apps or turn off your screen, with full media notification controls.
- **Instant Playlist Import (Spotify & YouTube)** — Paste a public **Spotify** playlist link to automatically match songs on YouTube into a new private playlist, or paste any **YouTube** playlist URL directly into Search.
- **Live Listening Rooms** — Start a room, share your 7-character room code, and listen in real time with friends. Host controls queue, seek, reorder, and playback state for everyone.
- **Smart Library & Custom Playlists** — Like songs, save YouTube playlists, create your own public or private playlists, and find tracks instantly with **Find in playlist** + **Sort**.
- **Gesture-First Controls** — Swipe tracks to add to queue (customizable left/right swipe in Settings), drag to reorder your live queue, and enjoy dynamic artwork-tinted player backgrounds.
- **Personalized Home Feed** — Pick your favorite artists and moods during Taste Setup (or anytime from your profile) to tailor your recommendations.
- **In-App Update Checks** — Get notified automatically when a new release (`.apk`, `.deb`, or `.exe`) drops on GitHub.

---

## Screenshots

<table>
  <tr>
    <td align="center">
      <img src="images/home-feed.jpeg" width="200" alt="Home Feed" /><br />
      <sub><b>Personalized Home</b></sub>
    </td>
    <td align="center">
      <img src="images/search-results.jpeg" width="200" alt="Search Results" /><br />
      <sub><b>Instant Search</b></sub>
    </td>
    <td align="center">
      <img src="images/playlist-view.jpeg" width="200" alt="Playlist View" /><br />
      <sub><b>Dynamic Playlist View</b></sub>
    </td>
    <td align="center">
      <img src="images/now-playing.jpeg" width="200" alt="Now Playing" /><br />
      <sub><b>Full-Screen Player</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="images/your-library.jpeg" width="200" alt="Your Library" /><br />
      <sub><b>Your Library</b></sub>
    </td>
    <td align="center">
      <img src="images/import-spotify-playlist.jpeg" width="200" alt="Import Spotify Playlist" /><br />
      <sub><b>Import Spotify Playlist</b></sub>
    </td>
    <td align="center">
      <img src="images/listening-room.jpeg" width="200" alt="Live Listening Room" /><br />
      <sub><b>Live Listening Room</b></sub>
    </td>
    <td align="center">
      <sub><i>More coming soon</i></sub>
    </td>
  </tr>
</table>

---

## Download & Install

Open the [**Latest Releases**](https://github.com/Chetan-KK/youtify/releases/latest) page and pick your platform:

- **Android (`.apk`)**: Download `youtify-*-arm64-v8a.apk` (recommended for most modern Android phones) and install it.
- **Linux (`.deb`)**: Download `youtify-*-linux-x64.deb` and install via:
  ```bash
  sudo apt install ./youtify-*-linux-x64.deb
  ```
- **Windows (`.exe`)**: Download `youtify-*-windows-x64-setup.exe` and run the installer.

---

## Developer Setup

### Tech Stack

- **App (`lib/`)**: Flutter (`Dart ^3.13.2`) for Android, Linux & Windows — `just_audio`, `just_audio_background`, `just_audio_media_kit`, `youtube_explode_dart`, `shared_preferences`, `flutter_dotenv`
- **Backend API (`server/`)**: Node.js (ESM), Express, Prisma ORM, PostgreSQL, JWT Auth, SSE (Server-Sent Events) for live room sync
- **CI/CD**: GitHub Actions (`.github/workflows/release-apk.yml`) builds and publishes signed split-ABI Android APKs, Linux `.deb`, and Windows `.exe` installers on push to `main` (and pre-releases on `staging`)

### Project Structure

```text
youtify/
├── lib/
│   ├── main.dart            # App entrypoint, theme, shell & tab navigation
│   ├── data/                # Curated catalog & defaults
│   ├── models/              # Media, playlist & user models
│   ├── screens/             # Home, Search, Library, Player, Room, Profile, Settings
│   ├── services/            # Auth, Player, Room SSE sync, Favorites, Playlists, Updates
│   └── widgets/             # Reusable media tiles, bottom bars, sheets & dialogs
├── server/
│   ├── prisma/              # PostgreSQL schema
│   └── src/                 # Express routes (auth, youtube, favorites, playlists, rooms)
└── assets/
    └── logo.png
```

### 1. Run the Backend (`server/`)

```bash
cd server
npm install
cp .env.example .env
```

Fill in `server/.env` (such as `DATABASE_URL`, `JWT_SECRET`, and YouTube/SMTP keys if needed), then sync Prisma and start the dev server:

```bash
npm run prisma:generate
npm run prisma:push
npm run dev
```

### 2. Configure & Run the Flutter App

Create a `.env` file in the repository root:

```env
AUTH_API_URL=https://youtify-server.vercel.app
APP_MODE=dev
DEV_API_URL=http://127.0.0.1:4000
```

> **Tip (Android USB debugging):** If you point `DEV_API_URL` to `http://127.0.0.1:4000`, run `adb reverse tcp:4000 tcp:4000` so your physical device can reach your local server.

Install dependencies and run:

```bash
flutter pub get
flutter run
```

To verify static analysis or build release packages locally:

```bash
flutter analyze
flutter build apk --split-per-abi
flutter build linux --release --split-debug-info=build/debug-info
flutter build windows --release
```

### 3. Push Notifications Setup (Optional — Free Firebase Spark Plan)

Room friend invites use **Firebase Cloud Messaging (FCM)**, which is **100% free** on Firebase's Spark (No-Cost) plan with no credit card required. The app still builds and runs without it.

1. Create a free project in the [Firebase Console](https://console.firebase.google.com/) and register an Android app with package name `com.chetankk.youtify`.
2. Download `google-services.json` and place it at `android/app/google-services.json` (git-ignored).
3. In Firebase Console -> **Project settings -> Service accounts**, click **Generate new private key** to download the JSON key, and set it in `server/.env` (and Vercel Environment Variables in production):
   ```env
   FIREBASE_SERVICE_ACCOUNT_JSON={"type":"service_account",...}
   ```

---

## Contributing

Contributions, bug reports, and feature ideas are welcome! Read the full [Contributing Guide](CONTRIBUTING.md) before getting started.

1. **Fork** the repository and create your feature branch:
   ```bash
   git checkout -b feat/your-feature-name
   ```
2. **Keep changes modular** — place screens in `lib/screens/`, reusable UI in `lib/widgets/`, state/API logic in `lib/services/`, and backend endpoints in `server/src/routes/`.
3. **Verify before opening a PR**:
   ```bash
   flutter analyze
   node --check server/src/index.js
   ```
4. **Open a Pull Request** with a clear description of what changed and screenshots/recordings if it touches UI.

Found a bug or have a suggestion? [Open an Issue](https://github.com/Chetan-KK/youtify/issues) on GitHub.

---

## License

This project is licensed under the [MIT License](LICENSE).

---

<div align="center">
  <sub>Made with Flutter &amp; Node.js • <a href="https://github.com/Chetan-KK/youtify">github.com/Chetan-KK/youtify</a></sub>
</div>
