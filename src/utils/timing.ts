const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))

/**
 * Resolves (or rejects) like `promise`, but never sooner than `ms`.
 * A local API answers in ~50ms, so a spinner would only flash; a short minimum makes
 * login/logout feel deliberate. Slow responses are not delayed any further.
 */
export async function atLeast<T>(promise: Promise<T>, ms = 700): Promise<T> {
  const [result] = await Promise.allSettled([promise, wait(ms)])
  if (result.status === 'rejected') throw result.reason
  return result.value
}
