/**
 * Shared Supabase Storage URL resolver.
 *
 * Eliminates the three copies of `getResolvedImageUrl` that existed across
 * the print page files. If the bucket name or CDN prefix ever changes, only
 * this file needs updating.
 *
 * Usage:
 *   import { getStorageUrl } from '@/lib/storage-url'
 *   const url = getStorageUrl(driver.photo_url, 'secure_uploads')
 *   const logo = getStorageUrl(company.logo_url, 'company-assets')
 */

const SUPABASE_URL = process.env.NEXT_PUBLIC_SUPABASE_URL!

/**
 * Resolves a Supabase Storage path or full URL to an absolute public URL.
 *
 * - If `path` is null/empty → returns null (caller should render a placeholder)
 * - If `path` already starts with 'http' → it's already a full URL, return as-is
 *   (handles legacy DB rows that stored the full URL instead of a relative path)
 * - Otherwise → constructs the public CDN URL for the given bucket
 */
export function getStorageUrl(path: string | null | undefined, bucket: string): string | null {
  if (!path) return null
  if (path.startsWith('http')) return path
  return `${SUPABASE_URL}/storage/v1/object/public/${bucket}/${path}`
}

/**
 * Convenience wrapper for the `secure_uploads` bucket (driver photos).
 */
export function getDriverPhotoUrl(path: string | null | undefined): string | null {
  return getStorageUrl(path, 'secure_uploads')
}

export const MAX_IMAGE_UPLOAD_BYTES = 1 * 1024 * 1024 // 1 MB

/**
 * Extracts the bucket-relative object path from a Supabase public URL or relative path,
 * stripping any cache-busting query string (e.g. `?t=123`).
 */
export function extractStoragePath(urlOrPath: string | null | undefined, bucket: string): string | null {
  if (!urlOrPath) return null
  const clean = urlOrPath.split('?')[0]
  if (!clean.startsWith('http')) return clean
  const marker = `/${bucket}/`
  const idx = clean.indexOf(marker)
  if (idx === -1) return null
  return clean.slice(idx + marker.length) || null
}

/**
 * Convenience wrapper for the `company-assets` bucket (logo, stamp).
 */
export function getCompanyAssetUrl(path: string | null | undefined): string | null {
  return getStorageUrl(path, 'company-assets')
}
