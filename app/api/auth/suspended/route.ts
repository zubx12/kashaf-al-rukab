import { NextRequest, NextResponse } from 'next/server'
import { createClient } from '@/lib/supabase/server'
import { isSuspendedDriver } from '@/lib/utils/auth'

/**
 * Signs a suspended driver out and returns them to the login page.
 * Pages cannot clear cookies themselves, so they redirect here.
 */
export async function GET(request: NextRequest) {
  const supabase = await createClient()
  const { data: { user } } = await supabase.auth.getUser()

  // Anyone who is not suspended keeps their session
  if (!user || !(await isSuspendedDriver(user.id))) {
    return NextResponse.redirect(new URL('/login', request.url))
  }

  await supabase.auth.signOut({ scope: 'local' })
  return NextResponse.redirect(new URL('/login?suspended=1', request.url))
}
