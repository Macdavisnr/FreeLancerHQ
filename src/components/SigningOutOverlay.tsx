import { BriefcaseBusiness } from 'lucide-react'
import Spinner from '@/components/Spinner'

/** Full-screen "Signing you out…" shown while logging out, so it doesn't happen in a blink. */
export default function SigningOutOverlay() {
  return (
    <div
      role="status"
      aria-live="polite"
      className="fixed inset-0 z-50 flex animate-fade items-center justify-center bg-canvas/70 backdrop-blur-sm"
    >
      <div className="flex animate-rise flex-col items-center gap-4 rounded-3xl border border-line bg-white px-10 py-8 shadow-xl">
        <span className="flex h-14 w-14 items-center justify-center rounded-2xl bg-sun text-sidebar">
          <BriefcaseBusiness size={28} strokeWidth={2.4} aria-hidden="true" />
        </span>
        <p className="flex items-center gap-2.5 font-semibold">
          <Spinner className="h-5 w-5 text-brand-600" />
          Signing you out…
        </p>
      </div>
    </div>
  )
}
