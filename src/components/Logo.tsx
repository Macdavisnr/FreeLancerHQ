import { BriefcaseBusiness } from 'lucide-react'

export default function Logo({ className = '' }: { className?: string }) {
  return (
    <div className={`flex items-center gap-3 text-lg font-bold text-white ${className}`}>
      <span className="flex h-8 w-8 items-center justify-center rounded-lg bg-sun text-sidebar">
        <BriefcaseBusiness size={18} strokeWidth={2.4} aria-hidden="true" />
      </span>
      FreelanceHQ
    </div>
  )
}
