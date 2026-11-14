import { useCallback, useRef, useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { LogOut, Settings, UserRound } from 'lucide-react'
import { useAuth } from '@/hooks/useAuth'
import { useDismiss } from '@/hooks/useDismiss'

const item = 'flex w-full items-center gap-3 px-4 py-2.5 text-left text-sm font-medium hover:bg-canvas'

/** The avatar in the top bar. Clicking it opens a small menu: who you are, Profile, Settings, Log out. */
export default function AccountMenu() {
  const { user, logout } = useAuth()
  const navigate = useNavigate()
  const [open, setOpen] = useState(false)
  const menu = useRef<HTMLDivElement>(null)
  const close = useCallback(() => setOpen(false), [])
  useDismiss(menu, open, close)

  async function handleLogout() {
    setOpen(false)
    await logout()
    // replace: so the browser's Back button can't return to a signed-in page
    navigate('/login', { replace: true })
  }

  return (
    <div ref={menu} className="relative">
      <button
        onClick={() => setOpen((o) => !o)}
        aria-label="Account menu"
        aria-expanded={open}
        aria-haspopup="menu"
        className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-sun font-bold transition hover:ring-4 hover:ring-sun/30"
      >
        {user?.name.charAt(0).toUpperCase()}
      </button>

      {open && (
        <div role="menu" className="absolute right-0 z-30 mt-2 w-64 overflow-hidden rounded-2xl border border-line bg-white shadow-xl">
          <div className="border-b border-line px-4 py-3">
            <p className="truncate font-bold">{user?.name}</p>
            <p className="truncate text-sm text-muted">{user?.email}</p>
          </div>
          <Link role="menuitem" to="/profile" onClick={close} className={item}>
            <UserRound size={18} className="text-muted" aria-hidden="true" />
            Profile
          </Link>
          <Link role="menuitem" to="/settings" onClick={close} className={item}>
            <Settings size={18} className="text-muted" aria-hidden="true" />
            Settings
          </Link>
          <button role="menuitem" onClick={handleLogout} className={`${item} border-t border-line text-red-600 hover:bg-red-50`}>
            <LogOut size={18} aria-hidden="true" />
            Log out
          </button>
        </div>
      )}
    </div>
  )
}
