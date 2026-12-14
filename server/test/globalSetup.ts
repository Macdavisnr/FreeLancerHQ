import { readFile } from 'node:fs/promises'
import pg from 'pg'

/** Runs once before all tests: create the test database if it's missing, then apply the schema. */
export default async function setup() {
  const url = new URL(process.env.DATABASE_URL!)
  const name = url.pathname.slice(1)

  // CREATE DATABASE has to be run while connected to a different database.
  const admin = new pg.Client({ connectionString: Object.assign(new URL(url), { pathname: '/postgres' }).toString() })
  await admin.connect()
  const exists = await admin.query('SELECT 1 FROM pg_database WHERE datname = $1', [name])
  if (!exists.rowCount) await admin.query(`CREATE DATABASE "${name}"`)
  await admin.end()

  // The schema is safe to run repeatedly, same as `yarn db:migrate`.
  const db = new pg.Client({ connectionString: url.toString() })
  await db.connect()
  await db.query(await readFile(new URL('../db/schema.sql', import.meta.url), 'utf8'))
  await db.end()
}
