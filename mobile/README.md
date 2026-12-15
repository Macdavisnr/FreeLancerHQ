# FreelanceHQ Mobile

The iOS and Android app for **FreelanceHQ**: clients, projects, invoices, payments and expenses for freelancers, in your pocket.

It's a Flutter app that talks to the same REST API as the FreelanceHQ web app. It has no backend of its own.

## Features

- **Log in** with your FreelanceHQ account. The session token is stored in the iOS Keychain / Android Keystore.
- **Sign up** in three steps, like the web app: name, email and account currency → the 6-digit code sent by email → a password. Signing up by SMS isn't on mobile yet.
- **Forgot password:** email → code → new password, which logs out every other device and signs you in.
- **Face ID** (Touch ID / fingerprint on other phones): offered once after a password login, with an on/off switch in More. Then "Use Face ID" on the login screen signs in with a key the server issued to this phone (90 days, renewed at each use, cancelled by a password change). Logging out keeps it.
- **Profile:** name, job title, email, phone (with its country code; saved in one standard form) and bio, plus changing your password. Changing it logs out other devices and turns Face ID off on this phone.
- **Settings:** business details, account currency (locked once the account has invoices, payments, expenses or projects), invoice prefix, payment terms, default note, and email notifications. Connecting Paystack stays on the website, since it needs a secret API key.
- **Proposals** (in More): filter by status; read every section; draft → sent → accepted or declined, and turn an accepted one into a project (its deliverables become tasks). Write one by hand or let the AI draft it from the client's job post ("Write it with AI": you review it before saving), with editable deliverables, timeline, price lines (scaled to the budget when saved), questions and terms. Share sends it as text to any app.
- **Reports** (in More, or Reports on the dashboard): this month's revenue, expenses, estimated profit and outstanding; revenue vs expenses for the last 6 months; each month's profit (losses in red). Export shares the same CSV file the web downloads.
- **Calendar** (in More, or Calendar on the dashboard's Upcoming card): a month grid (swipe or use the arrows) with coloured dots for events, task due dates, project starts and deadlines, and invoice due dates. Tap a day for its list; items open their project or invoice. Add, edit (date, optional time, client, notes) and delete your own events.
- **Documents** (in More, and on each client's and project's page): files with size, date and client / project. "Showing" filters the list and is where uploads are filed. Upload from the photo library (iPhone photos arrive as JPEG) or the Files app, several at once, up to 10 MB each. PDFs, images and text open in a viewer; any file can be saved or sent from the share sheet; delete asks first. Uploads go straight to storage without the login token, as on the web.
- **Home:** revenue this month (and the change vs last month), outstanding invoices, this month's expenses, what's due soon, and notifications.
- **Invoices:** filter by status, view an invoice, record payments, share the client's payment link, and create invoices in 3 steps (details → items → review).
- **Clients:** search, view billed / outstanding totals, related projects and invoices, call or email a client, and add or edit clients.
- **Projects:** progress from tasks, tick tasks off, add and delete tasks, change status, and add or edit projects.
- **Expenses:** monthly total, filter by category, and add, edit or delete expenses.

Not built yet (it shows a "coming soon" message): receipt scanning.

## Requirements

- Flutter with Dart SDK `^3.12`
- Xcode with an iOS 15.0+ simulator (for iOS)
- Android Studio with an emulator (for Android)
- The FreelanceHQ API running locally (see below)

## Getting started

### 1. Start the API

The API lives in `server/` at the root of this repo. From the repo root:

```bash
yarn dev:server   # API on http://localhost:4000
```

### 2. Install and run

From `mobile/`:

```bash
flutter pub get
flutter run                       # pick a device when asked
flutter run -d <device-id>        # or a specific one (see `flutter devices`)
```

If an iOS build fails with `xcodebuild encountered an error (74)` right after packages change, run the same command again. Xcode is still resolving Swift packages.

### Configuration

Two values are passed at run/build time with `--dart-define`:

| Name      | What it is                                       | Default                 |
| --------- | ------------------------------------------------ | ----------------------- |
| `API_URL` | The FreelanceHQ API                              | `http://localhost:4000` |
| `WEB_URL` | The web app, used for shareable invoice links    | `http://localhost:5180` |

```bash
flutter run --dart-define=API_URL=https://api.example.com --dart-define=WEB_URL=https://app.example.com
```

### Android emulator

The emulator reaches your computer at `10.0.2.2`, not `localhost`:

```bash
flutter run --dart-define=API_URL=http://10.0.2.2:4000
```

Android blocks plain `http://` by default. For local development, add `android:usesCleartextTraffic="true"` to the `<application>` tag in `android/app/src/debug/AndroidManifest.xml`. Release builds should use HTTPS.

## Project structure

```
lib/
├── main.dart              App entry: creates the API client and providers, chooses login vs app
├── core/                  Shared by every feature
│   ├── api_client.dart    HTTP client (Dio): base URL, auth header, { error } → ApiException
│   ├── app_state.dart     DataChanges (refresh after edits) and AppSettings (home currency)
│   ├── config.dart        API_URL / WEB_URL
│   ├── format.dart        Money and date formatting
│   ├── theme.dart         Colours, Plus Jakarta Sans, component styles
│   ├── token_storage.dart Secure token storage
│   └── widgets.dart       Reusable UI: cards, badges, filter pills, forms, loading/error states
└── features/              One folder per area
    ├── auth/              Login, session restore, logout
    ├── shell/             Bottom tab bar
    ├── dashboard/  invoices/  clients/  projects/  expenses/  notifications/  more/
```

Each feature folder follows the same pattern:

- `*_api.dart`: the models (mirroring the web app's TypeScript types) and the calls to that part of the API.
- `*_screen.dart`: the UI.

Screens never build URLs themselves.

After anything is created, edited or deleted, the screen calls `DataChanges.changed()`. Every open list then reloads quietly, so the dashboard, lists and detail pages stay in sync.

## Tests

```bash
flutter analyze
flutter test
```

`test/screens_test.dart` renders every screen at iPhone size, at normal and 130% text size, against a fake API that returns the same JSON shapes as the real server. A change to the API's response shape, or a layout that overflows, fails the tests. `test/auth_flows_test.dart` walks through sign-up and password reset the same way, including on a small phone at 130% text. `test/face_id_test.dart` covers Face ID with a fake prompt. `test/account_test.dart` covers Profile and Settings, `test/proposals_test.dart` Proposals, `test/reports_calendar_test.dart` Reports and Calendar, and `test/documents_test.dart` Documents. `test/crash_handling_test.dart` covers the crash screen.

### End to end, against the real API

`integration_test/auth_e2e_test.dart` taps through the real app on a simulator or device: it signs up, logs out, resets the password, then checks that the old password fails and the new one works. It needs the API running locally in development mode (with no email provider set, so the code appears on screen):

```bash
yarn dev:server                                      # from the repo root
cd mobile && flutter test integration_test -d <device id from `flutter devices`>
```

`integration_test/proposals_e2e_test.dart` takes a proposal from a new client to a project (it only presses "Write it with AI" to check the answer when the server has no AI key, which costs nothing). `integration_test/account_e2e_test.dart` edits the profile and settings against the real API (including its phone formatting). `integration_test/face_id_e2e_test.dart` does the same for Face ID on an iOS simulator; its header explains how to enrol a simulated face and answer the prompts from the Mac.

Each run adds one "E2E Tester" account with an `@freelancehq.test` email to your development database. It isn't part of `flutter test` or CI.

When it finishes, Flutter removes the app from the device, but iOS keeps the test account's login in the Keychain. To get the app back on the login screen:

```bash
xcrun simctl keychain <device id> reset   # simulator only: clears its saved logins
flutter run -d <device id>
```

## Keeping in sync with the API

The models in `lib/features/*/*_api.dart` mirror the web app's `src/types/*.ts`. If the API adds or renames a field, update the matching Dart model and the fake responses in `test/screens_test.dart`.
