import { Link } from 'react-router-dom'
import { ArrowLeft } from 'lucide-react'

interface Props {
  to: string
  label: string
  className?: string
}

/** "← Label" link for returning to the previous screen. */
export default function BackLink({ to, label, className = '' }: Props) {
  return (
    <Link
      to={to}
      className={`inline-flex items-center gap-1.5 text-sm font-semibold text-muted transition-colors hover:text-ink ${className}`}
    >
      <ArrowLeft size={16} strokeWidth={2.2} aria-hidden="true" />
      {label}
    </Link>
  )
}
