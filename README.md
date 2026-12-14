# FreeLancerHQ

All-in-one workspace for freelancers: manage clients, projects, invoices, payments and expenses in one place. Built with React, TypeScript, Vite and Tailwind CSS on the front end, and Node.js, Express and PostgreSQL on the back end.

The repo also holds the Flutter mobile app in [`mobile/`](mobile/README.md). It talks to the same API as the web app.

## Features

- **Dashboard**: revenue this month vs last month, outstanding invoices, expenses, active projects and an "Upcoming" list of deadlines, due tasks, meetings and invoice due dates.
- **Clients**: contact details, notes, archive, and each client's projects, invoices and documents.
- **Projects and tasks**: status, budget, start date, deadline, and tasks with optional due dates. Cross-project Tasks page.
- **Proposals**: write proposals (optionally with an AI assistant), send them, and convert accepted ones into projects.
- **Invoices**: line items, tax, server-calculated totals, multi-currency with exchange rates frozen when sent, print / PDF.
- **Email invoices and client links**: email a client a link to a public invoice page. No client login needed; the unguessable link is the permission.
- **Online payments with Paystack**: each freelancer connects their own Paystack account, and clients pay by card, bank transfer or USSD. Payments are confirmed server-to-server and by signed webhooks, and recorded exactly once.
- **Payments and expenses**: manual or online payments, expense categories, outstanding balances.
- **Calendar**: month view of meetings, task due dates, project start dates and deadlines, and invoice due dates.
- **Documents**: upload contracts, briefs and receipts, filed by client and project.
- **Reports**: revenue, expenses, profit and outstanding payments.
- **Notifications**: in-app bell, emails when a client pays, staged overdue reminders (1, 7, 14, 30 days, optionally to the client too) and a weekly summary, all run by a deduplicated scheduler.
- **Accounts**: sign-up verified by a one-time code (email or SMS), login, forgot password, profile and settings.

## Tech stack

| Layer | Tools |
| --- | --- |
| Front end | React 19, TypeScript, Vite, Tailwind CSS 4, React Router |
| Back end | Node.js, Express 5, Zod (validation), JWT (auth) |
| Database | PostgreSQL (`pg`, plain SQL) |
| Integrations | Cloudflare R2 via the S3 API (files), Paystack (payments), SMTP via Nodemailer (email), Twilio (SMS), Anthropic Claude (AI proposals), ExchangeRate-API (currency rates) |

## How it fits together

```text
React app (src/)  ──fetch /api/*──▶  Express API (server/src/)  ──SQL──▶  PostgreSQL
      │                                   │
      │                                   ├──▶ Paystack API      (start / verify payments)
      │                                   ◀── Paystack webhooks  (signed, verified)
      │                                   ├──▶ SMTP / Twilio     (emails, one-time codes)
      │                                   └──▶ File storage      (presigned URLs; R2 in production, disk in dev)
      └── public pages (/i/:token) need no login
```

- All business rules (totals, invoice status, ownership checks) live on the server. The browser is never trusted.
- Every query is scoped to the logged-in user (`user_id`), and every input is validated with Zod.
- Invoice status is derived, not stored, so it can't go out of date.

## Getting started

### Prerequisites

- Node.js 22 or newer
- Yarn 1 (`npm install -g yarn`)
- PostgreSQL 14 or newer, running locally

### 1. Install

```bash
yarn install
yarn --cwd server install
```

### 2. Configure the API

```bash
cp server/.env.example server/.env
```

Then edit `server/.env`. At minimum, set:

- `DATABASE_URL`: e.g. `postgresql://localhost:5432/freelancehq` (create the database first: `createdb freelancehq`)
- `JWT_SECRET`: a long random string
- `ENCRYPTION_KEY`: 32 random bytes in base64:
  `node -e "console.log(require('crypto').randomBytes(32).toString('base64'))"`

Everything else is optional. Without SMTP/Twilio, one-time codes and emails are printed in the API terminal (development only). Without an Anthropic key, only the AI proposal button is unavailable.

### 3. Create the database tables

```bash
yarn --cwd server db:migrate
```

The schema (`server/db/schema.sql`) is safe to run repeatedly.

### 4. Run

In two terminals:

```bash
yarn dev:server   # API on http://localhost:4000
yarn dev          # app on http://localhost:5180 (proxies /api to the API)
```

### Trying online payments

1. Create a Paystack account. Test mode needs no paperwork.
2. In the app, go to **Settings → Online payments** and paste your `sk_test_…` key.
3. Send an invoice in NGN, open its client link in a private window, and pay with a Paystack test card.

## Scripts

| Command | What it does |
| --- | --- |
| `yarn dev` | Front end dev server |
| `yarn dev:server` | API with auto-reload |
| `yarn build` | Type-check and build the front end |
| `yarn lint` | ESLint |
| `yarn --cwd server db:migrate` | Apply `server/db/schema.sql` |
| `yarn --cwd server typecheck` | Type-check the API and its tests |
| `yarn --cwd server test` | API tests against a separate `freelancehq_test` database (created on first run; set `TEST_DATABASE_URL` to use another) |

GitHub Actions (`.github/workflows/ci.yml`) runs lint, type-checks, builds and tests for the web app, API and mobile app on every pull request and on pushes to `develop` and `main`.

## Project structure

```text
src/                 React app
  pages/             one file per screen
  components/        shared UI (forms, tables, panels)
  services/          the only code that calls the API
  lib/api.ts         fetch wrapper: base URL, auth header, errors
  types/             TypeScript types mirroring the API
server/
  db/schema.sql      every table, with comments explaining the relationships
  src/routes/        one router per area (clients, invoices, public, paystack...)
  src/paystack.ts    Paystack calls and idempotent payment recording
  src/crypto.ts      AES-256-GCM encryption for stored API keys
  src/storage.ts     file storage: local disk (dev) or S3/R2, presigned URLs
  src/notifications.ts  alerts, emails and the scheduled jobs
  src/scheduler.ts   hourly timer; /api/cron/run for serverless hosts
mobile/              Flutter app (iOS and Android); see mobile/README.md
```

Vercel deploys only the web app and API. It skips `mobile/` (`.vercelignore`), and a push that only changes `mobile/` doesn't trigger a deploy (`ignoreCommand` in `vercel.json`).

## Security notes

- Passwords are hashed with bcrypt; one-time codes are stored only as keyed hashes.
- Payment-provider secret keys are encrypted at rest (AES-256-GCM) and never sent back to the browser.
- Paystack webhooks are verified with HMAC-SHA512 signatures; payment amounts are checked against what the server requested.
- Uploads: allow-listed file types, a size limit, random storage keys. Files go straight between the browser and storage through presigned URLs that expire within minutes; only safe types (PDF, images, text) may be previewed, everything else is downloaded.
- Changing or resetting a password ends every other login (token versioning), including Face ID on phones.
- Face ID on the mobile app uses a per-device sign-in key (256-bit random, stored only as a SHA-256 hash, valid 90 days). It is swapped for a new one at every use, and a replayed old key removes the device.
- Public invoice links use 256-bit random tokens and reveal nothing about other data.

## Roadmap

- Deployment (Vercel), cloud file storage, production database
- More automated tests (the API's sign-up, login, invoice, payment and account-privacy rules are covered; web screens are not yet)

## License

Not yet licensed. All rights reserved by the author.
