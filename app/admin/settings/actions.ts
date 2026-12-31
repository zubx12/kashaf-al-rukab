'use server'

import { revalidatePath } from 'next/cache'
import { redirect } from 'next/navigation'
import { createAdminClient } from '@/lib/supabase/admin'
import { MAX_IMAGE_UPLOAD_BYTES } from '@/lib/storage-url'
import { requireAdmin } from '@/lib/utils/auth'

const ASSET_EXTENSIONS = ['png', 'jpg', 'jpeg', 'webp', 'svg']

async function uploadCompanyAsset(
  admin: ReturnType<typeof createAdminClient>,
  prefix: 'logo' | 'stamp',
  file: File,
): Promise<string | undefined> {
  if (file.size > MAX_IMAGE_UPLOAD_BYTES) {
    throw new Error(`${prefix === 'logo' ? 'Logo' : 'Stamp'} must be under 1 MB.`)
  }

  const ext = (file.name.split('.').pop() || 'webp').toLowerCase()
  const path = `${prefix}.${ext}`
  const { error } = await admin.storage
    .from('company-assets')
    .upload(path, file, { upsert: true, contentType: file.type })

  if (error) return undefined

  // Clean up any stale file with a different extension (e.g. old logo.png when uploading logo.webp)
  const stalePaths = ASSET_EXTENSIONS
    .filter((e) => e !== ext)
    .map((e) => `${prefix}.${e}`)
  await admin.storage.from('company-assets').remove(stalePaths)

  const { data: urlData } = admin.storage.from('company-assets').getPublicUrl(path)
  return `${urlData.publicUrl}?t=${Date.now()}`
}

export async function saveCompanySettings(formData: FormData) {
  await requireAdmin()
  const admin = createAdminClient()

  const name_ar = formData.get('name_ar') as string
  const name_en = formData.get('name_en') as string
  const license_number = formData.get('license_number') as string
  const cr_number = formData.get('cr_number') as string
  const contact_phone = formData.get('contact_phone') as string
  const logo_file = formData.get('logo_file') as File | null
  const stamp_file = formData.get('stamp_file') as File | null

  let logo_url: string | undefined = undefined
  let stamp_url: string | undefined = undefined

  if (logo_file && logo_file.size > 0) {
    logo_url = await uploadCompanyAsset(admin, 'logo', logo_file)
  }

  if (stamp_file && stamp_file.size > 0) {
    stamp_url = await uploadCompanyAsset(admin, 'stamp', stamp_file)
  }

  const payload: Record<string, unknown> = {
    name_ar,
    name_en,
    license_number,
    cr_number,
    contact_phone,
    updated_at: new Date().toISOString(),
  }
  if (logo_url) payload.logo_url = logo_url
  if (stamp_url) payload.stamp_url = stamp_url

  const { error } = await admin
    .from('company_settings')
    .upsert({ id: 'default', ...payload })

  if (error) throw new Error('Failed to save settings: ' + error.message)

  revalidatePath('/admin/settings')
  redirect('/admin/settings')
}
