import { describe, expect, it } from 'vitest'
import { api, bearer, signUp, uniqueEmail } from './helpers.js'

describe('health', () => {
  it('answers', async () => {
    const res = await api().get('/api/health').expect(200)
    expect(res.body).toEqual({ status: 'ok' })
  })
})

describe('sign-up and login', () => {
  it('signs up with the one-time code, then logs in', async () => {
    const { email, password, token, user } = await signUp()
    expect(token).toBeTruthy()
    expect(user.email).toBe(email)

    const login = await api().post('/api/auth/login').send({ email, password }).expect(200)
    const me = await api().get('/api/auth/me').set(bearer(login.body.token)).expect(200)
    expect(me.body.user.email).toBe(email)
  })

  it('accepts the email in any letter case', async () => {
    const { email, password } = await signUp()
    await api().post('/api/auth/login').send({ email: email.toUpperCase(), password }).expect(200)
  })

  it('rejects a wrong code', async () => {
    const start = await api().post('/api/auth/register/start').send({ name: 'Test', email: uniqueEmail() }).expect(201)
    const wrong = start.body.devCode === '000000' ? '111111' : '000000'
    const res = await api().post('/api/auth/register/verify').send({ signupId: start.body.signupId, code: wrong }).expect(400)
    expect(res.body.error).toMatch(/not correct/)
  })

  it('refuses a second account with the same email', async () => {
    const { email } = await signUp()
    await api().post('/api/auth/register/start').send({ name: 'Again', email }).expect(409)
  })

  it('gives the same answer for a wrong password and an unknown email', async () => {
    const { email } = await signUp()
    const wrongPassword = await api().post('/api/auth/login').send({ email, password: 'not-the-password' }).expect(401)
    const unknownEmail = await api().post('/api/auth/login').send({ email: uniqueEmail(), password: 'whatever1' }).expect(401)
    expect(wrongPassword.body).toEqual(unknownEmail.body)
  })
})

describe('protected routes', () => {
  it('need a token', async () => {
    await api().get('/api/clients').expect(401)
    await api().get('/api/invoices').expect(401)
  })

  it('reject a forged token', async () => {
    await api().get('/api/auth/me').set(bearer('not.a.real.token')).expect(401)
  })
})
