import { RefreshCw, TriangleAlert } from 'lucide-react'
import { isRouteErrorResponse, useRouteError } from 'react-router-dom'
import Logo from '@/components/Logo'
import { btnPrimary, btnSecondary } from '@/lib/ui'

/**
 * Shown by the router when a page throws while rendering, instead of a blank white screen.
 * `fullPage` is the outermost fallback (public pages, or the app layout itself failing); the
 * inner one renders inside the app layout, so the sidebar stays usable.
 */
export default function RouteError({ fullPage = false }: { fullPage?: boolean }) {
  const error = useRouteError()

  // After a new deploy, an open tab may ask for a page file that no longer exists.
  // Reloading fetches the new version.
  const message = error instanceof Error ? error.message : isRouteErrorResponse(error) ? `${error.status} ${error.statusText}` : String(error)
  const staleVersion = /dynamically imported module|Importing a module script failed|error loading dynamically/i.test(message)

  const card = (
    <div role="alert" className="mx-auto w-full max-w-md animate-rise rounded-3xl border border-line bg-white p-8 text-center shadow-sm">
      <span className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl bg-coral/15 text-coral">
        {staleVersion ? <RefreshCw size={28} aria-hidden="true" /> : <TriangleAlert size={28} aria-hidden="true" />}
      </span>
      <h1 className="mt-5 text-2xl font-extrabold tracking-tight">
        {staleVersion ? 'A new version is available' : 'Something went wrong'}
      </h1>
      <p className="mt-2 text-muted">
        {staleVersion
          ? 'FreelanceHQ was updated while this tab was open. Reload to get the latest version.'
          : 'This page ran into a problem. Your data is safe. Try again, or head back to your dashboard.'}
      </p>
      {import.meta.env.DEV && !staleVersion && (
        <pre className="mt-4 max-h-40 overflow-auto rounded-xl bg-canvas p-3 text-left text-xs text-red-700">{message}</pre>
      )}
      <div className="mt-6 flex flex-wrap justify-center gap-3">
        <button type="button" className={btnPrimary} onClick={() => window.location.reload()}>
          <RefreshCw size={18} aria-hidden="true" />
          {staleVersion ? 'Reload' : 'Try again'}
        </button>
        {/* A full page load rather than <Link>, so whatever broke starts fresh */}
        <a href="/dashboard" className={btnSecondary}>Go to dashboard</a>
      </div>
    </div>
  )

  if (!fullPage) return <div className="py-10">{card}</div>

  return (
    <div className="flex min-h-screen flex-col items-center justify-center gap-8 bg-canvas px-4 py-12">
      <div className="rounded-2xl bg-sidebar px-4 py-3">
        <Logo />
      </div>
      {card}
    </div>
  )
}
