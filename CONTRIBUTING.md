# Contributing to Youtify

Thank you for your interest in contributing to **Youtify**! Whether you are fixing a bug, improving the UI, optimizing playback, or adding backend features, your contributions are welcome.

---

## Ways to Contribute

- **Report Bugs**: [Open an issue](https://github.com/Chetan-KK/youtify/issues) with steps to reproduce, expected vs. actual behavior, device/OS details, and logs if available.
- **Suggest Features**: Share your idea in an issue so we can align on design and scope before you spend time building it.
- **Submit Pull Requests**: Pick up an open issue or propose an improvement via a PR.

---

## Development Setup

### 1. Fork & Clone

```bash
git clone https://github.com/<your-username>/youtify.git
cd youtify
```

### 2. Backend (`server/`)

```bash
cd server
npm install
cp .env.example .env
```

Configure `server/.env` (`DATABASE_URL`, `JWT_SECRET`, etc.), then sync Prisma and start the dev server:

```bash
npm run prisma:generate
npm run prisma:push
npm run dev
```

### 3. Flutter App

Create a `.env` file in the repository root:

```env
AUTH_API_URL=https://youtify-server.vercel.app
APP_MODE=dev
DEV_API_URL=http://127.0.0.1:4000
```

If testing on a physical Android device over USB against your local server, forward the port:

```bash
adb reverse tcp:4000 tcp:4000
```

Then fetch packages and run:

```bash
flutter pub get
flutter run
```

### 4. Push Notifications (Optional — Free Firebase Spark Plan)

If you are working on friend room-invite push notifications:
1. Create a free Firebase project (Spark plan) and add an Android app with package `com.chetankk.youtify`.
2. Place `google-services.json` at `android/app/google-services.json` (already git-ignored; Gradle applies the Google Services plugin automatically only when this file exists).
3. Generate a Firebase service account private key JSON and set `FIREBASE_SERVICE_ACCOUNT_JSON` in `server/.env`.

---

## Project Conventions

- **Keep code modular**:
  - `lib/screens/` — full-page screens and tabs
  - `lib/widgets/` — reusable UI components, tiles, bottom bars, and sheets
  - `lib/services/` — state management, playback, room SSE sync, and API clients
  - `lib/models/` & `lib/data/` — data models and static catalogs
  - `server/src/routes/` — Express API endpoints
- **Reuse existing components** (e.g., `ProfileAvatar`, `UserAvatar`, `showAppConfirmSheet`, `showAppTextInputSheet`, `spotify*` theme constants) rather than duplicating UI or dialogs.
- **Never commit secrets**: keep `.env` files, keystores, and credentials out of git.

---

## Before Opening a Pull Request

1. Create a focused branch from `main`:
   ```bash
   git checkout -b feat/your-change
   ```
2. Run static checks and confirm there are zero errors or warnings:
   ```bash
   flutter analyze
   node --check server/src/index.js
   ```
3. Include a clear summary in your PR description:
   - What changed and why
   - Screenshots or screen recordings for any UI changes
   - How you verified the changes

---

## License

By contributing to Youtify, you agree that your contributions will be licensed under the [MIT License](LICENSE).
