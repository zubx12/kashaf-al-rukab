'use client'

import { useRef, useState, ChangeEvent } from 'react'

interface CompressedImageInputProps {
  name: string
  accept: string
  maxPx?: number
  quality?: number
  className?: string
}

/**
 * File input that compresses raster images (PNG/JPEG/WebP) on a client canvas
 * before form submission while leaving SVGs untouched.
 */
export function CompressedImageInput({
  name,
  accept,
  maxPx = 600,
  quality = 0.84,
  className,
}: CompressedImageInputProps) {
  const inputRef = useRef<HTMLInputElement>(null)
  const [sizeInfo, setSizeInfo] = useState<string | null>(null)

  const handleChange = (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) {
      setSizeInfo(null)
      return
    }

    // SVGs are already vector/tiny — do not rasterize them
    if (file.type === 'image/svg+xml' || file.name.toLowerCase().endsWith('.svg')) {
      setSizeInfo(`${Math.round(file.size / 1024)} KB (SVG)`)
      return
    }

    const img = new Image()
    const url = URL.createObjectURL(file)

    img.onload = () => {
      URL.revokeObjectURL(url)
      let { width, height } = img

      if (width > maxPx || height > maxPx) {
        if (width > height) {
          height = Math.round((height * maxPx) / width)
          width = maxPx
        } else {
          width = Math.round((width * maxPx) / height)
          height = maxPx
        }
      }

      const canvas = document.createElement('canvas')
      canvas.width = width
      canvas.height = height
      const ctx = canvas.getContext('2d')
      if (!ctx) return

      ctx.imageSmoothingQuality = 'high'
      ctx.drawImage(img, 0, 0, width, height)

      // WebP preserves alpha transparency while compressing much better than PNG
      canvas.toBlob(
        (blob) => {
          if (!blob || !inputRef.current) return
          const baseName = file.name.replace(/\.[^.]+$/, '') || name
          const chosen = blob.size < file.size || width < img.naturalWidth
            ? new File([blob], `${baseName}.webp`, { type: 'image/webp' })
            : file

          try {
            const dt = new DataTransfer()
            dt.items.add(chosen)
            inputRef.current.files = dt.files
            setSizeInfo(`Ready: ${Math.max(1, Math.round(chosen.size / 1024))} KB`)
          } catch {
            setSizeInfo(`${Math.max(1, Math.round(file.size / 1024))} KB`)
          }
        },
        'image/webp',
        quality,
      )
    }

    img.onerror = () => URL.revokeObjectURL(url)
    img.src = url
  }

  return (
    <div className="space-y-1">
      <input
        ref={inputRef}
        name={name}
        type="file"
        accept={accept}
        onChange={handleChange}
        className={className}
      />
      {sizeInfo && <p className="text-xs text-text-secondary">{sizeInfo}</p>}
    </div>
  )
}
