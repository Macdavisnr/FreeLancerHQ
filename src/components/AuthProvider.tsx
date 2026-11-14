import { useEffect, useMemo, useState, type ReactNode } from 'react'
import SigningOutOverlay from '@/components/SigningOutOverlay'
import { AuthContext, type AuthContextValue } from '@/lib/auth-context'
import * as authService from '@/services/authService'
import type { User } from '@/types/auth'
import { atLeast } from '@/utils/timing'

export default function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null)
  const [loading, setLoading] = useState(true)
  const [signingOut, setSigningOut] = useState(false)

  // On first load, check whether a session already exists.
  useEffect(() => {
    authService
      .getCurrentUser()
      .catch(() => null) // server unreachable: show the login page instead of hanging
      .then((u) => {
        setUser(u)
        setLoading(false)
      })
  }, [])

  const value = useMemo<AuthContextValue>(
    () => ({
      user,
      loading,
      // atLeast(): keep the button's spinner up long enough to be seen, even when the API answers instantly.
      login: async (input) => setUser(await atLeast(authService.login(input))),
      completeSignup: async (input) => setUser(await atLeast(authService.completeSignup(input))),
      resetPassword: async (input) => setUser(await atLeast(authService.resetPassword(input))),
      updateUser: setUser,
      logout: async () => {
        setSigningOut(true)
        await atLeast(authService.logout(), 900)
        setUser(null)
        setSigningOut(false)
      },
    }),
    [user, loading],
  )

  return (
    <AuthContext.Provider value={value}>
      {children}
      {signingOut && <SigningOutOverlay />}
    </AuthContext.Provider>
  )
}
