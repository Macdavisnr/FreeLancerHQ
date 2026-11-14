import type { LucideIcon } from 'lucide-react'

const TONES = {
  green: { icon: 'bg-emerald-100 text-emerald-700', glow: 'bg-emerald-200' },
  amber: { icon: 'bg-amber-100 text-amber-700', glow: 'bg-amber-200' },
  blue: { icon: 'bg-sky-100 text-sky-700', glow: 'bg-sky-200' },
  red: { icon: 'bg-red-100 text-red-700', glow: 'bg-red-200' },
} as const

interface Props {
  label: string
  value: string
  note: string
  tone: keyof typeof TONES
  icon: LucideIcon
}

export default function StatCard({ label, value, note, tone, icon: Icon }: Props) {
  return (
    // group: lets the glow react when the whole card is hovered (group-hover:)
    <div className="group relative h-full overflow-hidden rounded-2xl border border-line bg-white/85 p-5 shadow-sm backdrop-blur transition duration-200 hover:-translate-y-1 hover:shadow-lg">
      {/* Soft corner glow in the card's own colour */}
      <span
        aria-hidden="true"
        className={`pointer-events-none absolute -top-12 -right-12 h-36 w-36 rounded-full opacity-60 blur-2xl transition-transform duration-500 group-hover:scale-125 ${TONES[tone].glow}`}
      />
      <div className="relative">
        <span className={`mb-4 flex h-10 w-10 items-center justify-center rounded-xl ${TONES[tone].icon}`}>
          <Icon size={20} aria-hidden="true" />
        </span>
        <p className="text-muted">{label}</p>
        <p className="text-3xl font-extrabold tracking-tight">{value}</p>
        <p className="text-sm text-muted">{note}</p>
      </div>
    </div>
  )
}
