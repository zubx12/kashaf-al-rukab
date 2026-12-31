import { requireAdmin } from '@/lib/utils/auth'

export default async function Page() {
  await requireAdmin()
  return <div>Placeholder</div>
}
