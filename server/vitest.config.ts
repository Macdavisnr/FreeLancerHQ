import { defineConfig } from 'vitest/config'

/*
 * Tests run the real Express app against a separate database (freelancehq_test by default), so
 * your development data is never touched. Everything the app needs is set here, before any app
 * code loads, and server/.env is not read at all: a test run on your machine sees exactly what CI
 * sees (CI has no .env), and a real SMTP_HOST can't make sign-up send real emails.
 */
process.env.DOTENV_CONFIG_PATH = '.env.tests-do-not-read-this'
process.env.DATABASE_URL = process.env.TEST_DATABASE_URL ?? 'postgresql://localhost:5432/freelancehq_test'
Object.assign(process.env, {
  NODE_ENV: 'test',
  JWT_SECRET: 'test-secret-not-for-production',
  // 32 bytes of zeros: a valid shape for src/crypto.ts, and obviously not a real key
  ENCRYPTION_KEY: Buffer.alloc(32).toString('base64'),
  SCHEDULER: 'off',
  STORAGE_DRIVER: 'local',
  SMTP_HOST: '',
  TWILIO_ACCOUNT_SID: '',
  ANTHROPIC_API_KEY: '',
  CRON_SECRET: '',
})

export default defineConfig({
  test: {
    include: ['test/**/*.test.ts'],
    globalSetup: ['test/globalSetup.ts'],
    setupFiles: ['test/setup.ts'],
  },
})
