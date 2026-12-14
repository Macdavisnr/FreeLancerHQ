import { randomUUID } from 'node:crypto'
import request from 'supertest'
import { app } from '../src/app.js'

export const api = () => request(app)

/** A fresh, unique email per call, so tests never collide with each other or with earlier runs. */
export const uniqueEmail = () => `test-${randomUUID()}@example.com`

/**
 * Signs up through the real three-step flow. Outside production with no SMTP configured, the
 * API returns the one-time code as devCode, which stands in for reading the email.
 */
export async function signUp(email = uniqueEmail(), password = 'correct-horse-battery') {
  const start = await api().post('/api/auth/register/start').send({ name: 'Test User', email }).expect(201)
  const verify = await api()
    .post('/api/auth/register/verify')
    .send({ signupId: start.body.signupId, code: start.body.devCode })
    .expect(200)
  const complete = await api()
    .post('/api/auth/register/complete')
    .send({ signupToken: verify.body.signupToken, password, confirmPassword: password })
    .expect(201)
  return { email, password, token: complete.body.token as string, user: complete.body.user }
}

export const bearer = (token: string) => ({ Authorization: `Bearer ${token}` })

export async function createClient(token: string, name = 'BrightLabs') {
  const res = await api().post('/api/clients').set(bearer(token)).send({ name, email: uniqueEmail() }).expect(201)
  return res.body.client as { id: string; name: string }
}
