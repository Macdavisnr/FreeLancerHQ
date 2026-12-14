import { defineConfig } from 'vitest/config'

/*
 * Tests run the real Express app against a separate database (freelancehq_test by default), so
 * your development data is never touched. These are set before any app code loads, and dotenv
 * never overrides a variable that's already set, so server/.env can't leak in (e.g. a real
 * SMTP_HOST would make sign-up send real emails instead of returning the code).
 */
process.env.DATABASE_URL = process.env.TEST_DATABASE_URL ?? 'postgresql://localhost:5432/freelancehq_test'
Object.assign(process.env, {
  NODE_ENV: 'test',
  JWT_SECRET: 'test-secret-not-for-production',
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
