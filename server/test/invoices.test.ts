import { describe, expect, it } from 'vitest'
import { api, bearer, createClient, signUp } from './helpers.js'

const today = new Date().toISOString().slice(0, 10)
const nextMonth = new Date(Date.now() + 30 * 86_400_000).toISOString().slice(0, 10)

async function createInvoice(token: string, clientId: string) {
  const res = await api()
    .post('/api/invoices')
    .set(bearer(token))
    .send({
      clientId,
      issueDate: today,
      dueDate: nextMonth,
      taxRate: 10,
      items: [
        { description: 'Design', quantity: 2, unitPrice: 100 },
        { description: 'Hosting', quantity: 1, unitPrice: 50.5 },
      ],
    })
    .expect(201)
  return res.body
}

const pay = (token: string, invoiceId: string, amount: number) =>
  api().post(`/api/invoices/${invoiceId}/payments`).set(bearer(token)).send({ amount, paidOn: today })

describe('invoices', () => {
  it('works out subtotal, tax and total from the lines', async () => {
    const { token } = await signUp()
    const client = await createClient(token)
    const { invoice, items } = await createInvoice(token, client.id)

    expect(items).toHaveLength(2)
    expect(invoice.subtotal).toBe(250.5)
    expect(invoice.tax).toBe(25.05)
    expect(invoice.total).toBe(275.55)
    expect(invoice.balance).toBe(275.55)
    expect(invoice.status).toBe('draft')
  })

  it('rejects an invoice with no lines', async () => {
    const { token } = await signUp()
    const client = await createClient(token)
    const res = await api()
      .post('/api/invoices')
      .set(bearer(token))
      .send({ clientId: client.id, issueDate: today, dueDate: nextMonth, items: [] })
      .expect(400)
    expect(res.body.error).toMatch(/at least one line/)
  })
})

describe('payments', () => {
  it('follows draft -> sent -> paid, and refuses bad payments on the way', async () => {
    const { token } = await signUp()
    const client = await createClient(token)
    const { invoice } = await createInvoice(token, client.id)

    // A draft can't be paid.
    await pay(token, invoice.id, 10).expect(409)

    // Mark as sent without emailing.
    const sent = await api().post(`/api/invoices/${invoice.id}/send`).set(bearer(token)).send({}).expect(200)
    expect(sent.body.invoice.status).toBe('sent')
    expect(sent.body.invoice.publicToken).toBeTruthy()

    // More than the balance is refused.
    const tooMuch = await pay(token, invoice.id, 300).expect(400)
    expect(tooMuch.body.error).toMatch(/more than the balance/)

    // A part payment leaves the rest due.
    const part = await pay(token, invoice.id, 100).expect(201)
    expect(part.body.invoice.paid).toBe(100)
    expect(part.body.invoice.balance).toBe(175.55)
    expect(part.body.invoice.status).toBe('sent')

    // Paying the rest marks it paid.
    const rest = await pay(token, invoice.id, 175.55).expect(201)
    expect(rest.body.invoice.balance).toBe(0)
    expect(rest.body.invoice.status).toBe('paid')
    expect(rest.body.payments).toHaveLength(2)

    // Nothing more can be paid.
    await pay(token, invoice.id, 0.01).expect(400)
  })

  it('shows the invoice publicly by its link, without a login', async () => {
    const { token } = await signUp()
    const client = await createClient(token)
    const { invoice } = await createInvoice(token, client.id)
    const sent = await api().post(`/api/invoices/${invoice.id}/send`).set(bearer(token)).send({}).expect(200)

    await api().get(`/api/public/invoices/${sent.body.invoice.publicToken}`).expect(200)
    await api().get('/api/public/invoices/not-a-real-token').expect(404)
  })
})

describe('privacy between accounts', () => {
  it("one user can't see or change another user's clients and invoices", async () => {
    const alice = await signUp()
    const bob = await signUp()
    const client = await createClient(alice.token, 'Alice Client')
    const { invoice } = await createInvoice(alice.token, client.id)

    await api().get(`/api/clients/${client.id}`).set(bearer(bob.token)).expect(404)
    await api().get(`/api/invoices/${invoice.id}`).set(bearer(bob.token)).expect(404)
    await pay(bob.token, invoice.id, 10).expect(404)
    await api().delete(`/api/invoices/${invoice.id}`).set(bearer(bob.token)).expect(404)

    const bobsList = await api().get('/api/clients').set(bearer(bob.token)).expect(200)
    expect(bobsList.body.clients).toEqual([])

    // Alice still has everything.
    await api().get(`/api/invoices/${invoice.id}`).set(bearer(alice.token)).expect(200)
  })

  it("won't invoice another user's client", async () => {
    const alice = await signUp()
    const bob = await signUp()
    const alicesClient = await createClient(alice.token)
    const res = await api()
      .post('/api/invoices')
      .set(bearer(bob.token))
      .send({ clientId: alicesClient.id, issueDate: today, dueDate: nextMonth, items: [{ description: 'x', quantity: 1, unitPrice: 1 }] })
    expect([400, 404]).toContain(res.status)
  })
})
