import { useEffect, useRef, useState } from 'react'

const reducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches

/**
 * Animates a number from where it was to `target`, e.g. 0 → 12,500 over ~0.9s.
 * requestAnimationFrame calls us once per screen refresh, so the count is as smooth as the display allows.
 */
export function useCountUp(target: number, duration = 900) {
  const [value, setValue] = useState(0)
  const from = useRef(0)

  useEffect(() => {
    if (reducedMotion()) return
    const start = performance.now()
    const begin = from.current
    let frame = requestAnimationFrame(function tick(now) {
      const t = Math.min(1, (now - start) / duration)
      const eased = 1 - (1 - t) ** 3 // ease-out: fast at first, gently settling on the target
      from.current = begin + (target - begin) * eased
      // Whole numbers while moving (no flickering decimals), the exact amount at the end.
      setValue(t < 1 ? Math.round(from.current) : target)
      if (t < 1) frame = requestAnimationFrame(tick)
    })
    return () => cancelAnimationFrame(frame)
  }, [target, duration])

  return reducedMotion() ? target : value
}
