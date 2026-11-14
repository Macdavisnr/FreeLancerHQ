import { Menu, Search } from 'lucide-react'
import AccountMenu from '@/components/AccountMenu'
import NotificationBell from '@/components/NotificationBell'

export default function Topbar({ onMenuClick }: { onMenuClick: () => void }) {
  return (
    <header className="print:hidden flex items-center justify-between gap-3 px-6 pt-4 md:px-8">
      <button
        onClick={onMenuClick}
        aria-label="Open menu"
        className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-line bg-white md:hidden"
      >
        <Menu size={18} aria-hidden="true" />
      </button>
      <div className="relative w-full max-w-md">
        <Search size={18} aria-hidden="true" className="pointer-events-none absolute top-1/2 left-3.5 -translate-y-1/2 text-muted" />
        <input
          type="search"
          placeholder="Search"
          aria-label="Search"
          className="w-full rounded-xl border border-line bg-white py-2.5 pr-4 pl-10 text-sm outline-none focus:border-brand-600"
        />
      </div>
      <div className="ml-auto flex shrink-0 items-center gap-3">
        <NotificationBell />
        <AccountMenu />
      </div>
    </header>
  )
}
