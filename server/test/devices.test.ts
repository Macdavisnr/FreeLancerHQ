import { describe, expect, it } from 'vitest'
import { pool } from '../src/db.js'
import { api, bearer, signUp } from './helpers.js'

/** Turns Face ID on for a new phone, like the mobile app does right after a password login. */
async function addDevice(token: string) {
  const res = await api().post('/api/auth/devices').set(bearer(token)).send({ name: 'iPhone' }).expect(201)
  return res.body as { deviceId: string; deviceKey: string; expiresAt: string }
}

const deviceLogin = (deviceId: string, deviceKey: string) =>
  api().post('/api/auth/device-login').send({ deviceId, deviceKey })

describe('Face ID device keys', () => {
  it('signs in with the key, and swaps it for a new one each time', async () => {
    const { token, email } = await signUp()
    const device = await addDevice(token)
    expect(device.deviceKey.length).toBeGreaterThan(40)

    const first = await deviceLogin(device.deviceId, device.deviceKey).expect(200)
    expect(first.body.user.email).toBe(email)
    expect(first.body.deviceKey).not.toBe(device.deviceKey)
    await api().get('/api/auth/me').set(bearer(first.body.token)).expect(200)

    // The new key works next time.
    await deviceLogin(device.deviceId, first.body.deviceKey).expect(200)
  })

  it('never stores the key itself', async () => {
    const { token } = await signUp()
    const device = await addDevice(token)
    const { rows } = await pool.query('SELECT key_hash FROM device_keys WHERE id = $1', [device.deviceId])
    expect(rows[0].key_hash).not.toContain(device.deviceKey)
    expect(rows[0].key_hash).toMatch(/^[0-9a-f]{64}$/)
  })

  it('a copied old key, used after the real phone moved on, cancels the device for both', async () => {
    const { token } = await signUp()
    const device = await addDevice(token)
    const real = await deviceLogin(device.deviceId, device.deviceKey).expect(200) // the phone moves on

    // Someone replays the old key: refused, and the device is removed...
    const replay = await deviceLogin(device.deviceId, device.deviceKey).expect(401)
    expect(replay.body.error).toMatch(/Log in with your password/)
    // ...so the phone's current key is refused too, until Face ID is turned on again.
    await deviceLogin(device.deviceId, real.body.deviceKey).expect(401)
  })

  it('changing the password cancels every device key', async () => {
    const { token, password } = await signUp()
    const device = await addDevice(token)
    await api()
      .put('/api/profile/password')
      .set(bearer(token))
      .send({ currentPassword: password, newPassword: 'a-new-password', confirmPassword: 'a-new-password' })
      .expect(200)
    await deviceLogin(device.deviceId, device.deviceKey).expect(401)
  })

  it('an expired key is refused', async () => {
    const { token } = await signUp()
    const device = await addDevice(token)
    await pool.query("UPDATE device_keys SET expires_at = now() - interval '1 minute' WHERE id = $1", [device.deviceId])
    await deviceLogin(device.deviceId, device.deviceKey).expect(401)
  })

  it('turning Face ID off removes the key, and only the owner can do that', async () => {
    const alice = await signUp()
    const bob = await signUp()
    const device = await addDevice(alice.token)

    await api().delete(`/api/auth/devices/${device.deviceId}`).set(bearer(bob.token)).expect(204)
    await deviceLogin(device.deviceId, device.deviceKey).expect(200) // Bob couldn't remove it

    const again = await addDevice(alice.token)
    await api().delete(`/api/auth/devices/${again.deviceId}`).set(bearer(alice.token)).expect(204)
    await deviceLogin(again.deviceId, again.deviceKey).expect(401)
  })

  it('needs a login to add a device, and rejects junk', async () => {
    await api().post('/api/auth/devices').send({ name: 'iPhone' }).expect(401)
    await deviceLogin('not-a-uuid', 'x').expect(400)
    await deviceLogin('00000000-0000-4000-8000-000000000000', 'whatever').expect(401)
  })

  it('keeps at most 10 devices per account, dropping the oldest', async () => {
    const { token } = await signUp()
    const first = await addDevice(token)
    for (let i = 0; i < 10; i++) await addDevice(token)
    await deviceLogin(first.deviceId, first.deviceKey).expect(401)
  })
})
