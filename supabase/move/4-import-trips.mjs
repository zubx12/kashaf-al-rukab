// Uploads the trips export to the NEW Supabase project named in an env file.
// Usage: node supabase/move/4-import-trips.mjs <trips-export.csv> [env file, default .env.local]
// Safe to run again: rows that already exist are left alone.
import fs from 'fs'

const OLD_PROJECT = 'fyzmoksublgbcceytenh'
const [csv, envFile = '.env.local'] = process.argv.slice(2)
if (!csv) throw new Error('Give the path of the trips export CSV.')

const env = {}
for (const line of fs.readFileSync(envFile, 'utf8').split(/\r?\n/)) {
  const i = line.indexOf('=')
  if (i > 0 && !line.startsWith('#')) env[line.slice(0, i).trim()] = line.slice(i + 1).trim().replace(/^"|"$/g, '')
}
const url = env.NEXT_PUBLIC_SUPABASE_URL?.replace(/\/$/, '')
const key = env.SUPABASE_SERVICE_ROLE_KEY
if (!url || !key) throw new Error('Supabase URL or service key is missing from ' + envFile)
if (url.includes(OLD_PROJECT)) throw new Error(envFile + ' still points to the OLD project. Nothing was sent.')

const text = fs.readFileSync(csv, 'utf8').replace(/^\uFEFF?"?export_data"?/, '').replace(/["\s]/g, '')
const data = JSON.parse(Buffer.from(text, 'base64').toString('utf8'))
if (data.part !== 'trips') throw new Error('This is not the trips export.')

const headers = { apikey: key, 'Content-Type': 'application/json' }
if (key.startsWith('eyJ')) headers.Authorization = `Bearer ${key}` // older style keys

async function count(table) {
  const r = await fetch(`${url}/rest/v1/${table}?select=id`, { method: 'HEAD', headers: { ...headers, Prefer: 'count=exact', Range: '0-0' } })
  if (!r.ok) throw new Error(`Cannot read ${table}: status ${r.status}`)
  return Number(r.headers.get('content-range').split('/')[1])
}

if ((await count('drivers')) === 0) throw new Error('Import the drivers first. Nothing was sent.')

for (const table of ['trips', 'passengers', 'trip_passengers']) {
  const rows = data['public.' + table]
  for (let i = 0; i < rows.length; i += 500) {
    const r = await fetch(`${url}/rest/v1/${table}?on_conflict=id`, {
      method: 'POST',
      headers: { ...headers, Prefer: 'resolution=ignore-duplicates,return=minimal' },
      body: JSON.stringify(rows.slice(i, i + 500)),
    })
    if (!r.ok) throw new Error(`${table} stopped at row ${i}: status ${r.status} ${JSON.parse(await r.text()).message ?? ''}`)
  }
  console.log(table, 'exported:', rows.length, '| now in new project:', await count(table))
}
