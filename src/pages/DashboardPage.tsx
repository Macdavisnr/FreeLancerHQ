import { useEffect, useState, type CSSProperties } from 'react'
import { CalendarDays, ChartColumn, FileText, FolderKanban, Hourglass, ListTodo, Plus, Receipt, TrendingUp, type LucideIcon } from 'lucide-react'
import { Link } from 'react-router-dom'
import StatCard from '@/components/StatCard'
import { useAuth } from '@/hooks/useAuth'
import { useCountUp } from '@/hooks/useCountUp'
import { getDashboard } from '@/services/dashboardService'
import type { Dashboard } from '@/types/dashboard'
import { daysUntil, formatCompactCurrency, formatCurrency, formatDate } from '@/utils/format'

/** Percentage change from `previous` to `current`, e.g. 42.8 or -12.5. null when there is no baseline. */
function percentChange(current: number, previous: number) {
  return previous === 0 ? null : ((current - previous) / previous) * 100
}

function formatPercent(value: number) {
  return `${value >= 0 ? '+' : '−'}${Math.abs(value).toFixed(1)}%`
}

function monthLabel(month: string) {
  const [y, m] = month.split('-').map(Number)
  return new Date(y, m - 1, 1).toLocaleDateString(undefined, { month: 'short' })
}

/** 'Today', 'Tomorrow', 'Friday' (within a week), otherwise '24 Oct 2026'. */
function relativeDay(date: string) {
  const days = daysUntil(date)
  if (days === 0) return 'Today'
  if (days === 1) return 'Tomorrow'
  if (days < 7) {
    const [y, m, d] = date.split('-').map(Number)
    return new Date(y, m - 1, d).toLocaleDateString(undefined, { weekday: 'long' })
  }
  return formatDate(date)
}

function greeting() {
  const hour = new Date().getHours()
  if (hour < 12) return 'Good morning'
  if (hour < 18) return 'Good afternoon'
  return 'Good evening'
}

/** Same colours as the calendar, so an item looks the same everywhere. */
const UPCOMING: Record<Dashboard['upcoming'][number]['kind'], { icon: LucideIcon; tone: string }> = {
  event: { icon: CalendarDays, tone: 'bg-brand-50 text-brand-700' },
  task: { icon: ListTodo, tone: 'bg-emerald-50 text-emerald-700' },
  project: { icon: FolderKanban, tone: 'bg-sky-50 text-sky-700' },
  invoice: { icon: FileText, tone: 'bg-amber-50 text-amber-800' },
}

/** Delays the entrance animation of the n-th item, so items appear one after another. */
const stagger = (n: number, step = 70): CSSProperties => ({ animationDelay: `${n * step}ms` })

const card = 'rounded-2xl border border-line bg-gradient-to-br from-white/95 to-brand-50/70 p-6 shadow-sm backdrop-blur'

export default function DashboardPage() {
  const { user } = useAuth()
  const [data, setData] = useState<Dashboard | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    getDashboard()
      .then(setData)
      .catch((err) => setError(err instanceof Error ? err.message : 'Could not load the dashboard.'))
  }, [])

  const months = data?.revenueByMonth ?? []
  const current = months[months.length - 1]
  const previous = months[months.length - 2]
  const growth = data ? percentChange(data.revenueThisMonth, data.revenueLastMonth) : null
  const maxAmount = Math.max(1, ...months.map((m) => m.amount))

  // The numbers count up from 0 once the data arrives.
  const revenue = useCountUp(data?.revenueThisMonth ?? 0)
  const outstanding = useCountUp(data?.outstanding ?? 0)
  const activeProjects = useCountUp(data?.activeProjects ?? 0)
  const expenses = useCountUp(data?.expensesThisMonth ?? 0)

  const today = new Date().toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long' })

  return (
    // isolate: starts a new stacking layer, so the -z-10 background stays behind the cards but above the page colour.
    <div className="relative isolate">
      {/* Soft colour drifting behind the whole dashboard */}
      {/* The mask fades the layer out towards its bottom edge, so the clipped blobs never show a hard line. */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute -inset-6 -z-10 overflow-hidden [mask-image:linear-gradient(to_bottom,black_60%,transparent)] md:-inset-x-8"
      >
        {/* Faint dot grid: one tiny dot drawn with a radial gradient, repeated every 22px */}
        <div className="absolute inset-0 bg-[radial-gradient(var(--color-brand-600)_1px,transparent_1px)] [background-size:22px_22px] opacity-[0.08]" />
        <div className="absolute top-1/4 -left-24 h-[28rem] w-[28rem] animate-drift rounded-full bg-brand-600/15 blur-3xl" />
        <div
          className="absolute top-1/2 -right-24 h-96 w-96 animate-drift rounded-full bg-sun/20 blur-3xl"
          style={{ animationDelay: '-11s' }}
        />
      </div>

      {/* Welcome banner with its own, stronger aurora */}
      <section className="relative mb-6 animate-rise overflow-hidden rounded-3xl bg-sidebar px-6 py-8 text-white shadow-lg md:px-10 md:py-10">
        <div aria-hidden="true" className="pointer-events-none absolute inset-0">
          <div className="absolute -top-24 -left-16 h-72 w-72 animate-drift rounded-full bg-brand-600/70 blur-3xl" />
          <div
            className="absolute -right-10 -bottom-28 h-80 w-80 animate-drift rounded-full bg-sun/45 blur-3xl"
            style={{ animationDelay: '-7s', animationDuration: '26s' }}
          />
          <div
            className="absolute top-0 left-1/2 h-56 w-56 animate-drift rounded-full bg-coral/40 blur-3xl"
            style={{ animationDelay: '-15s', animationDuration: '30s' }}
          />
        </div>
        <div className="relative flex flex-wrap items-end justify-between gap-6">
          <div>
            <p className="text-sm font-semibold text-white/70">{today}</p>
            <h1 className="mt-1 text-3xl font-extrabold tracking-tight md:text-4xl">
              {greeting()}, {user?.name}
            </h1>
            <p className="mt-2 max-w-md text-white/80">Here is how your business is doing today.</p>
          </div>
          <div className="flex flex-wrap gap-3">
            <Link
              to="/reports"
              className="inline-flex items-center gap-2 rounded-xl border border-white/25 bg-white/10 px-5 py-3 font-semibold backdrop-blur transition-colors hover:bg-white/20"
            >
              <ChartColumn size={18} aria-hidden="true" />
              Reports
            </Link>
            <Link
              to="/invoices/new"
              className="inline-flex items-center gap-2 rounded-xl bg-sun px-5 py-3 font-bold text-ink shadow-md transition hover:-translate-y-0.5 hover:shadow-lg"
            >
              <Plus size={18} aria-hidden="true" />
              New invoice
            </Link>
          </div>
        </div>
      </section>

      {error && <p className="mb-4 text-sm text-red-600">{error}</p>}

      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <div className="animate-rise" style={stagger(1)}>
          <StatCard
            label="Revenue"
            value={formatCurrency(revenue)}
            note={growth === null ? 'Received this month' : `${formatPercent(growth)} vs last month`}
            tone="green"
            icon={TrendingUp}
          />
        </div>
        <div className="animate-rise" style={stagger(2)}>
          <StatCard
            label="Outstanding"
            value={formatCurrency(outstanding)}
            note={`${data?.outstandingCount ?? 0} unpaid invoice${data?.outstandingCount === 1 ? '' : 's'}`}
            tone="amber"
            icon={Hourglass}
          />
        </div>
        <div className="animate-rise" style={stagger(3)}>
          <StatCard
            label="Active projects"
            value={String(activeProjects)}
            note={`${data?.projectsDueThisWeek ?? 0} due this week`}
            tone="blue"
            icon={FolderKanban}
          />
        </div>
        <div className="animate-rise" style={stagger(4)}>
          <StatCard label="Expenses" value={formatCurrency(expenses)} note="This month" tone="red" icon={Receipt} />
        </div>
      </div>

      <div className="mt-4 grid gap-4 lg:grid-cols-2">
        <section className={`${card} animate-rise`} style={stagger(5)}>
          <div className="mb-5 flex flex-wrap items-center justify-between gap-2">
            <h2 className="font-bold">Revenue, last 6 months</h2>
            {growth !== null && previous && (
              <span
                className={`rounded-full px-3 py-1 text-xs font-bold ${
                  growth >= 0 ? 'bg-emerald-100 text-emerald-700' : 'bg-red-100 text-red-700'
                }`}
              >
                {growth >= 0 ? '▲' : '▼'} {formatPercent(growth)} vs {monthLabel(previous.month)}
              </span>
            )}
          </div>

          <div className="relative flex h-48 items-end gap-3">
            {/* Guide lines behind the bars */}
            <div aria-hidden="true" className="pointer-events-none absolute inset-x-0 top-[22%] bottom-0 flex flex-col justify-between">
              {[0, 1, 2, 3].map((n) => (
                <span key={n} className="border-t border-dashed border-brand-600/15" />
              ))}
            </div>
            {months.map((m, i) => {
              const isLatest = m === current
              const change = i > 0 ? percentChange(m.amount, months[i - 1].amount) : null
              return (
                <div
                  key={m.month}
                  className="group relative flex h-full flex-1 flex-col items-center justify-end gap-1"
                  title={`${monthLabel(m.month)}: ${formatCurrency(m.amount)}${change === null ? '' : ` (${formatPercent(change)} vs previous month)`}`}
                >
                  <span className={`text-xs font-semibold ${isLatest ? 'text-brand-700' : 'text-muted'}`}>
                    {formatCompactCurrency(m.amount)}
                  </span>
                  <div
                    style={{ height: `${Math.max((m.amount / maxAmount) * 78, 2)}%`, ...stagger(i, 90) }}
                    className={`w-full origin-bottom animate-grow rounded-lg transition-colors ${
                      isLatest
                        ? 'bg-gradient-to-t from-brand-700 to-brand-600 shadow-md shadow-brand-600/30'
                        : 'bg-brand-100 group-hover:bg-brand-600/40'
                    }`}
                  />
                </div>
              )
            })}
          </div>
          <div className="mt-2 flex gap-3">
            {months.map((m) => (
              <span key={m.month} className="flex-1 text-center text-xs font-medium text-muted">
                {monthLabel(m.month)}
              </span>
            ))}
          </div>
        </section>

        <section className={`${card} animate-rise`} style={stagger(6)}>
          <div className="mb-4 flex items-center justify-between">
            <h2 className="font-bold">Upcoming</h2>
            <Link to="/calendar" className="text-sm font-semibold text-brand-700">Calendar</Link>
          </div>
          {data && data.upcoming.length === 0 && (
            <p className="text-muted">Nothing due in the next 14 days.</p>
          )}
          <ul className="space-y-1">
            {data?.upcoming.map((item, i) => {
              const { icon: Icon, tone } = UPCOMING[item.kind]
              return (
                <li
                  key={i}
                  className="flex animate-rise items-center gap-3 rounded-xl px-2 py-2 transition-colors hover:bg-canvas"
                  style={stagger(i + 6, 60)}
                >
                  <span className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-xl ${tone}`} aria-hidden="true">
                    <Icon size={17} />
                  </span>
                  <span className="min-w-0 flex-1">
                    {item.kind === 'project' ? `Project deadline: ${item.label}` : item.label}
                  </span>
                  <span className="shrink-0 text-sm text-muted">
                    {relativeDay(item.date)}
                    {item.time && `, ${item.time}`}
                  </span>
                </li>
              )
            })}
          </ul>
        </section>
      </div>
    </div>
  )
}
