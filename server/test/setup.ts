import { afterAll } from 'vitest'
import { pool } from '../src/db.js'

// Close each test file's database connections so the run can exit cleanly.
afterAll(() => pool.end())
