-- One-time setup for a NEW, EMPTY Supabase project.
-- Paste the whole file into Supabase > SQL Editor and run it once.
-- Contains every file in supabase/migrations/ in order, then the extras at the end.
-- Do not run it on the old project.

BEGIN;

-- ===== 20260802000000_initial_schema.sql =====
-- 1. Create custom types
CREATE TYPE booking_price_type AS ENUM ('cash', 'deferred');
CREATE TYPE trip_status AS ENUM ('scheduled', 'completed', 'cancelled');
CREATE TYPE driver_status AS ENUM ('active', 'suspended');
CREATE TYPE quote_status AS ENUM ('pending', 'converted', 'rejected');
CREATE TYPE user_role AS ENUM ('admin', 'driver');
CREATE TYPE document_type_enum AS ENUM ('contract', 'manifest', 'inspection');

-- 2. Create tables
CREATE TABLE public.clients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    contact_phone TEXT,
    contact_email TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.bookings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_number SERIAL NOT NULL UNIQUE,
    client_id UUID NOT NULL REFERENCES public.clients(id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.contracts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id UUID NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
    party_two_name TEXT NOT NULL,
    route_from TEXT NOT NULL,
    route_to TEXT NOT NULL,
    price NUMERIC NOT NULL,
    price_type booking_price_type NOT NULL,
    trip_duration TEXT,
    contract_date DATE NOT NULL,
    cancellation_policy_text TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.vehicles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    plate_number TEXT NOT NULL UNIQUE,
    vehicle_type TEXT NOT NULL,
    registration_number TEXT NOT NULL,
    registration_expiry DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    role user_role NOT NULL,
    full_name TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.drivers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    auth_user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    nationality TEXT NOT NULL,
    mobile_number TEXT NOT NULL,
    residence_number TEXT NOT NULL,
    card_number TEXT NOT NULL,
    photo_url TEXT,
    vehicle_id UUID REFERENCES public.vehicles(id) ON DELETE SET NULL,
    status driver_status NOT NULL DEFAULT 'active',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.passengers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name TEXT NOT NULL,
    nationality TEXT NOT NULL,
    passport_number TEXT,
    visa_number TEXT,
    document_image_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.trips (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trip_number SERIAL NOT NULL UNIQUE,
    booking_id UUID REFERENCES public.bookings(id) ON DELETE SET NULL,
    driver_id UUID NOT NULL REFERENCES public.drivers(id) ON DELETE RESTRICT,
    vehicle_id UUID NOT NULL REFERENCES public.vehicles(id) ON DELETE RESTRICT,
    pickup_location TEXT NOT NULL,
    dropoff_location TEXT NOT NULL,
    trip_date DATE NOT NULL,
    trip_time TIME NOT NULL,
    price NUMERIC NOT NULL,
    price_type booking_price_type NOT NULL,
    status trip_status NOT NULL DEFAULT 'scheduled',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.trip_passengers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trip_id UUID NOT NULL REFERENCES public.trips(id) ON DELETE CASCADE,
    passenger_id UUID NOT NULL REFERENCES public.passengers(id) ON DELETE CASCADE,
    seq_number INTEGER NOT NULL,
    UNIQUE(trip_id, passenger_id)
);

CREATE TABLE public.vehicle_inspections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vehicle_id UUID NOT NULL REFERENCES public.vehicles(id) ON DELETE RESTRICT,
    driver_id UUID NOT NULL REFERENCES public.drivers(id) ON DELETE RESTRICT,
    inspection_date DATE NOT NULL DEFAULT CURRENT_DATE,
    -- Dashboard indicators
    fuel_indicator_ok BOOLEAN NOT NULL,
    temp_indicator_ok BOOLEAN NOT NULL,
    oil_pressure_ok BOOLEAN NOT NULL,
    check_engine_light_ok BOOLEAN NOT NULL,
    abs_light_ok BOOLEAN NOT NULL,
    warning_lights_ok BOOLEAN NOT NULL,
    -- External inspection
    tires_pressure_ok BOOLEAN NOT NULL,
    lights_front_rear_ok BOOLEAN NOT NULL,
    warning_signals_ok BOOLEAN NOT NULL,
    glass_mirrors_ok BOOLEAN NOT NULL,
    no_leaks_ok BOOLEAN NOT NULL,
    -- Safety equipment
    fire_extinguisher_ok BOOLEAN NOT NULL,
    warning_triangle_ok BOOLEAN NOT NULL,
    first_aid_kit_ok BOOLEAN NOT NULL,
    glass_hammer_ok BOOLEAN NOT NULL,
    seatbelts_ok BOOLEAN NOT NULL,
    
    notes TEXT,
    driver_declaration_confirmed BOOLEAN NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.quotes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    client_id UUID REFERENCES public.clients(id) ON DELETE CASCADE,
    route_from TEXT NOT NULL,
    route_to TEXT NOT NULL,
    estimated_price NUMERIC NOT NULL,
    status quote_status NOT NULL DEFAULT 'pending',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_type document_type_enum NOT NULL,
    document_number SERIAL NOT NULL UNIQUE,
    related_booking_id UUID REFERENCES public.bookings(id) ON DELETE CASCADE,
    related_trip_id UUID REFERENCES public.trips(id) ON DELETE CASCADE,
    related_inspection_id UUID REFERENCES public.vehicle_inspections(id) ON DELETE CASCADE,
    pdf_url TEXT NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sender_admin_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
    recipient_driver_id UUID REFERENCES public.drivers(id) ON DELETE CASCADE,
    body TEXT NOT NULL,
    sent_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Row Level Security (RLS)

-- Helper function to check if user is admin
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.profiles 
    WHERE id = auth.uid() AND role = 'admin'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Enable RLS on all tables
ALTER TABLE public.clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contracts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vehicles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.passengers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trips ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trip_passengers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vehicle_inspections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quotes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- Basic stub policies (TODO: refine in Phase 1 when auth is fully wired up)

-- Admin has full access to everything
CREATE POLICY admin_all ON public.clients FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.bookings FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.contracts FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.vehicles FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.profiles FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.drivers FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.passengers FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.trips FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.trip_passengers FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.vehicle_inspections FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.quotes FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.documents FOR ALL TO authenticated USING (public.is_admin());
CREATE POLICY admin_all ON public.messages FOR ALL TO authenticated USING (public.is_admin());

-- Driver restricted access stubs
-- Drivers can read their own profile
CREATE POLICY driver_read_profile ON public.profiles FOR SELECT TO authenticated USING (id = auth.uid());
CREATE POLICY driver_update_profile ON public.profiles FOR UPDATE TO authenticated USING (id = auth.uid());

-- Drivers can read their own driver record
CREATE POLICY driver_read_self ON public.drivers FOR SELECT TO authenticated USING (auth_user_id = auth.uid());

-- Drivers can read/write their own trips
CREATE POLICY driver_trips_select ON public.trips FOR SELECT TO authenticated USING (driver_id IN (SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()));
CREATE POLICY driver_trips_update ON public.trips FOR UPDATE TO authenticated USING (driver_id IN (SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()));
CREATE POLICY driver_trips_insert ON public.trips FOR INSERT TO authenticated WITH CHECK (driver_id IN (SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()));

-- Drivers can read/write their own vehicle inspections
CREATE POLICY driver_inspections_select ON public.vehicle_inspections FOR SELECT TO authenticated USING (driver_id IN (SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()));
CREATE POLICY driver_inspections_insert ON public.vehicle_inspections FOR INSERT TO authenticated WITH CHECK (driver_id IN (SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()));

-- Drivers can read their assigned vehicle
CREATE POLICY driver_read_vehicle ON public.vehicles FOR SELECT TO authenticated USING (id IN (SELECT vehicle_id FROM public.drivers WHERE auth_user_id = auth.uid()));

-- Drivers can read documents related to their trips or inspections
CREATE POLICY driver_read_documents ON public.documents FOR SELECT TO authenticated USING (
    related_trip_id IN (SELECT id FROM public.trips WHERE driver_id IN (SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()))
    OR related_inspection_id IN (SELECT id FROM public.vehicle_inspections WHERE driver_id IN (SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()))
);

-- Drivers can read messages sent to them (or broadcast where recipient_driver_id is null)
CREATE POLICY driver_read_messages ON public.messages FOR SELECT TO authenticated USING (
    recipient_driver_id IN (SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()) OR recipient_driver_id IS NULL
);


-- ===== 20260802010000_driver_passenger_rls.sql =====
-- Allow drivers to read passengers linked to their own trips
CREATE POLICY driver_read_trip_passengers ON public.trip_passengers
  FOR SELECT TO authenticated
  USING (
    trip_id IN (
      SELECT id FROM public.trips
      WHERE driver_id IN (
        SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()
      )
    )
  );

-- Allow drivers to insert passengers into their own trips
CREATE POLICY driver_insert_trip_passengers ON public.trip_passengers
  FOR INSERT TO authenticated
  WITH CHECK (
    trip_id IN (
      SELECT id FROM public.trips
      WHERE driver_id IN (
        SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()
      )
    )
  );

-- Allow drivers to read passengers linked to their own trips
CREATE POLICY driver_read_passengers ON public.passengers
  FOR SELECT TO authenticated
  USING (
    id IN (
      SELECT passenger_id FROM public.trip_passengers
      WHERE trip_id IN (
        SELECT id FROM public.trips
        WHERE driver_id IN (
          SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()
        )
      )
    )
  );

-- Allow drivers to insert new passengers
CREATE POLICY driver_insert_passengers ON public.passengers
  FOR INSERT TO authenticated
  WITH CHECK (true);

-- Allow drivers to update passengers on their own trips
CREATE POLICY driver_update_passengers ON public.passengers
  FOR UPDATE TO authenticated
  USING (
    id IN (
      SELECT passenger_id FROM public.trip_passengers
      WHERE trip_id IN (
        SELECT id FROM public.trips
        WHERE driver_id IN (
          SELECT id FROM public.drivers WHERE auth_user_id = auth.uid()
        )
      )
    )
  );


-- ===== 20260806000000_company_settings_reminders.sql =====
-- Company settings: singleton row storing name, logo, stamp, CR, license, phone
CREATE TABLE IF NOT EXISTS public.company_settings (
  id TEXT PRIMARY KEY DEFAULT 'default',
  name_ar TEXT NOT NULL DEFAULT 'كشاف الركاب للنقل',
  name_en TEXT NOT NULL DEFAULT 'Kashaf Al Rukab Transport',
  license_number TEXT NOT NULL DEFAULT '',
  cr_number TEXT NOT NULL DEFAULT '',
  contact_phone TEXT NOT NULL DEFAULT '',
  logo_url TEXT,
  stamp_url TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.company_settings ENABLE ROW LEVEL SECURITY;
CREATE POLICY admin_all ON public.company_settings FOR ALL TO authenticated USING (public.is_admin());
-- Also allow public read so print pages (server components) can load settings
CREATE POLICY allow_read ON public.company_settings FOR SELECT USING (true);

-- Seed the default row
INSERT INTO public.company_settings (id, name_ar, name_en)
VALUES ('default', 'كشاف الركاب للنقل', 'Kashaf Al Rukab Transport')
ON CONFLICT (id) DO NOTHING;

-- Reminders: standalone text reminders optionally tied to a booking
CREATE TABLE IF NOT EXISTS public.reminders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  body TEXT NOT NULL,
  due_date DATE,
  is_done BOOLEAN NOT NULL DEFAULT FALSE,
  related_booking_id UUID REFERENCES public.bookings(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.reminders ENABLE ROW LEVEL SECURITY;
CREATE POLICY admin_all ON public.reminders FOR ALL TO authenticated USING (public.is_admin());

-- Add read_at to messages for unread tracking
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS read_at TIMESTAMPTZ;


-- ===== 20260815000000_custom_access_token_hook.sql =====
-- Custom Access Token Hook: Embeds user_role into JWT claims
-- This eliminates the need for a separate profiles query on every request.
--
-- IMPORTANT: After applying this migration, you must enable the hook in:
-- Supabase Dashboard → Authentication → Hooks → Custom Access Token
-- Select the function: public.custom_access_token_hook

create or replace function public.custom_access_token_hook(event jsonb)
returns jsonb
language plpgsql
stable
as $$
  declare
    claims jsonb;
    user_role text;
  begin
    claims := event->'claims';

    -- Look up the user's role from the profiles table
    select role::text into user_role
    from public.profiles
    where id = (event->>'user_id')::uuid;

    if user_role is not null then
      -- Ensure app_metadata exists
      if jsonb_typeof(claims->'app_metadata') is null then
        claims := jsonb_set(claims, '{app_metadata}', '{}');
      end if;

      -- Inject the role into app_metadata.user_role
      claims := jsonb_set(claims, '{app_metadata, user_role}', to_jsonb(user_role));

      -- Update the claims in the event
      event := jsonb_set(event, '{claims}', claims);
    end if;

    return event;
  end;
$$;

-- Grant execute to supabase_auth_admin (required for auth hooks)
grant execute
  on function public.custom_access_token_hook
  to supabase_auth_admin;

-- Revoke from public roles for security (SECURITY DEFINER-like function
-- should not be callable by authenticated/anon users directly)
revoke execute
  on function public.custom_access_token_hook
  from authenticated, anon, public;

-- Grant read access to profiles table for the auth admin role
-- (needed so the hook can look up the role)
grant select on table public.profiles to supabase_auth_admin;


-- ===== 20260815100000_performance_indexes.sql =====
-- Performance Indexes Migration
-- Uses IF NOT EXISTS and conditional blocks to be safe regardless of migration order.

-- trips: most queried table
CREATE INDEX IF NOT EXISTS idx_trips_driver_id      ON public.trips (driver_id);
CREATE INDEX IF NOT EXISTS idx_trips_trip_date      ON public.trips (trip_date);
CREATE INDEX IF NOT EXISTS idx_trips_status         ON public.trips (status);
CREATE INDEX IF NOT EXISTS idx_trips_created_at     ON public.trips (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_trips_driver_created ON public.trips (driver_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_trips_status_date    ON public.trips (status, trip_date);

-- trip_passengers
CREATE INDEX IF NOT EXISTS idx_trip_passengers_trip_id ON public.trip_passengers (trip_id);

-- drivers
CREATE INDEX IF NOT EXISTS idx_drivers_auth_user_id ON public.drivers (auth_user_id);

-- messages: ensure read_at column exists first, then index it
ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS read_at TIMESTAMPTZ;
CREATE INDEX IF NOT EXISTS idx_messages_read_at     ON public.messages (read_at) WHERE read_at IS NULL;

-- reminders (only if table exists — created in a later migration)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'reminders') THEN
    CREATE INDEX IF NOT EXISTS idx_reminders_is_done ON public.reminders (is_done, due_date) WHERE is_done = false;
  END IF;
END $$;


-- ===== 20260815110000_auto_delete_old_trips.sql =====
-- Auto-delete trips older than 4 days for drivers
-- Uses pg_cron to run a cleanup job every day at midnight (UTC)

-- Step 1: Enable pg_cron extension (safe if already enabled)
CREATE EXTENSION IF NOT EXISTS pg_cron;

-- Step 2: Grant usage to postgres role (required by Supabase)
GRANT USAGE ON SCHEMA cron TO postgres;

-- Step 3: Create a function that deletes trips older than 4 days
-- (trip_passengers are cascade-deleted automatically via FK)
CREATE OR REPLACE FUNCTION public.delete_old_driver_trips()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  DELETE FROM public.trips
  WHERE created_at < NOW() - INTERVAL '4 days';
END;
$$;

-- Step 4: Schedule the job — runs every day at 00:00 UTC
SELECT cron.schedule(
  'delete-old-driver-trips',       -- job name (unique)
  '0 0 * * *',                     -- cron: daily at midnight UTC
  'SELECT public.delete_old_driver_trips()'
);


-- ===== 20260815133253_add_driver_login_email.sql =====
-- Tier 2 Driver Login Optimization: add login_email to drivers table
--
-- Rationale: the driver login action previously needed 3 network round-trips:
--   1. SELECT auth_user_id FROM drivers WHERE full_name ILIKE $1
--   2. auth.admin.getUserById(auth_user_id)  ← extra HTTP call just to get email
--   3. signInWithPassword(email, password)
--
-- By storing the email directly on drivers (denormalized), step 2 is eliminated:
--   1. SELECT login_email FROM drivers WHERE full_name ILIKE $1
--   2. signInWithPassword(login_email, password)
--
-- The functional index below additionally converts the ILIKE full-scan into
-- an O(log n) index seek, shaving ~30-40ms off the DB lookup.

-- 1. Add the column (nullable initially so backfill can run first)
ALTER TABLE public.drivers
  ADD COLUMN IF NOT EXISTS login_email TEXT;

-- 2. Backfill from auth.users for all existing drivers
UPDATE public.drivers d
SET login_email = u.email
FROM auth.users u
WHERE d.auth_user_id = u.id
  AND d.login_email IS NULL;

-- 3. Enforce NOT NULL after backfill
ALTER TABLE public.drivers
  ALTER COLUMN login_email SET NOT NULL;

-- 4. Unique constraint — one email maps to exactly one driver
--    (ADD CONSTRAINT has no IF NOT EXISTS in Postgres; use a DO block instead)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'drivers_login_email_unique'
      AND conrelid = 'public.drivers'::regclass
  ) THEN
    ALTER TABLE public.drivers
      ADD CONSTRAINT drivers_login_email_unique UNIQUE (login_email);
  END IF;
END $$;

-- 5. Functional B-tree index for case-insensitive name lookup
--    Converts: ILIKE full-scan → index seek
--    Query pattern: WHERE lower(full_name) = lower($1)
CREATE INDEX IF NOT EXISTS idx_drivers_lower_full_name
  ON public.drivers (lower(full_name));


-- ===== 20260816000000_vehicle_optional_registration.sql =====
-- Make vehicle registration fields optional so vehicles can be created
-- with just a plate number and filled in later by the admin.
ALTER TABLE public.vehicles
  ALTER COLUMN registration_number DROP NOT NULL,
  ALTER COLUMN registration_expiry DROP NOT NULL;


-- ===== 20260819000000_fix_driver_delete_cascade.sql =====
-- Fix driver deletion: change ON DELETE RESTRICT → ON DELETE SET NULL
-- for trips and vehicle_inspections so that deleting a driver is never
-- blocked by FK constraints. Historical trips/inspections are preserved
-- with driver_id set to NULL — matching the UI copy:
--   "Trips already recorded will not be deleted."
--
-- Root cause: trips.driver_id and vehicle_inspections.driver_id both had
-- ON DELETE RESTRICT, which aborted the entire auth.users → profiles → drivers
-- cascade whenever the driver had any recorded trips or inspections.
--
-- Additionally, both columns were NOT NULL, which would have rejected the
-- SET NULL behaviour even after changing the FK action. Both constraints
-- are relaxed here together.

-- ── trips.driver_id ──────────────────────────────────────────────────────────

-- 1a. Drop NOT NULL constraint (required before SET NULL FK can fire)
ALTER TABLE public.trips
  ALTER COLUMN driver_id DROP NOT NULL;

-- 1b. Replace RESTRICT FK with SET NULL FK
ALTER TABLE public.trips
  DROP CONSTRAINT IF EXISTS trips_driver_id_fkey;

ALTER TABLE public.trips
  ADD CONSTRAINT trips_driver_id_fkey
  FOREIGN KEY (driver_id)
  REFERENCES public.drivers(id)
  ON DELETE SET NULL;

-- ── vehicle_inspections.driver_id ────────────────────────────────────────────

-- 2a. Drop NOT NULL constraint
ALTER TABLE public.vehicle_inspections
  ALTER COLUMN driver_id DROP NOT NULL;

-- 2b. Replace RESTRICT FK with SET NULL FK
ALTER TABLE public.vehicle_inspections
  DROP CONSTRAINT IF EXISTS vehicle_inspections_driver_id_fkey;

ALTER TABLE public.vehicle_inspections
  ADD CONSTRAINT vehicle_inspections_driver_id_fkey
  FOREIGN KEY (driver_id)
  REFERENCES public.drivers(id)
  ON DELETE SET NULL;


-- ===== 20260822000000_secure_uploads_public_read.sql =====
-- ─────────────────────────────────────────────────────────────────────────────
-- Migration: Make secure_uploads bucket publicly readable
--
-- Root cause of driver photo not showing in PDF:
--   • The `secure_uploads` bucket was private (Supabase default for named buckets).
--   • .getPublicUrl() always returns a URL string — it does NOT validate whether
--     the bucket is actually public or whether an RLS policy permits access.
--   • The <img src={photo_url}> in print pages silently received a 403 Forbidden
--     from Supabase Storage and rendered a broken image placeholder.
--   • No storage.objects RLS policies existed for this bucket in any prior migration.
--
-- Fix:
--   1. Upsert the bucket row with public = true.
--   2. Create a public-read Storage policy (SELECT) so the URLs returned by
--      .getPublicUrl() are actually accessible without authentication.
--   3. Restrict INSERT / UPDATE / DELETE to the service role so only server-side
--      admin code (createAdminClient) can write to this bucket.
--
-- Note: Driver photos appear on printed PDF documents that are shared with
-- clients, so public read access is appropriate and expected.
-- ─────────────────────────────────────────────────────────────────────────────

-- 1. Create or update the bucket to be public
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'secure_uploads',
  'secure_uploads',
  true,
  10485760,  -- 10 MB per file
  ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
  SET public            = true,
      file_size_limit   = 10485760,
      allowed_mime_types = ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp'];

-- 2. Public read — anyone can GET objects from this bucket
--    (required so <img src={supabase_public_url}> returns 200 in print pages)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename  = 'objects'
      AND policyname = 'Public read secure_uploads'
  ) THEN
    CREATE POLICY "Public read secure_uploads"
      ON storage.objects
      FOR SELECT
      USING ( bucket_id = 'secure_uploads' );
  END IF;
END $$;

-- 3. Service-role write — only the admin client (SUPABASE_SERVICE_ROLE_KEY)
--    may insert new objects (uploads from server actions)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename  = 'objects'
      AND policyname = 'Service role insert secure_uploads'
  ) THEN
    CREATE POLICY "Service role insert secure_uploads"
      ON storage.objects
      FOR INSERT
      WITH CHECK (
        bucket_id = 'secure_uploads'
        AND auth.role() = 'service_role'
      );
  END IF;
END $$;

-- 4. Service-role update — allow the admin client to replace/overwrite objects
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename  = 'objects'
      AND policyname = 'Service role update secure_uploads'
  ) THEN
    CREATE POLICY "Service role update secure_uploads"
      ON storage.objects
      FOR UPDATE
      USING (
        bucket_id = 'secure_uploads'
        AND auth.role() = 'service_role'
      );
  END IF;
END $$;

-- 5. Service-role delete — allow the admin client to remove old photos on update/delete
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename  = 'objects'
      AND policyname = 'Service role delete secure_uploads'
  ) THEN
    CREATE POLICY "Service role delete secure_uploads"
      ON storage.objects
      FOR DELETE
      USING (
        bucket_id = 'secure_uploads'
        AND auth.role() = 'service_role'
      );
  END IF;
END $$;


-- ===== 20260922000000_scan_cache.sql =====
-- Persistent scan cache: stores AI extraction results keyed by image hash.
-- Eliminates redundant Gemini API calls when the same document is scanned again
-- (e.g. same passport across trips, shared passenger list scanned by multiple drivers).
-- 24-hour TTL auto-expires entries; cron cleanup is optional.

CREATE TABLE IF NOT EXISTS scan_cache (
  image_hash  TEXT PRIMARY KEY,
  result      JSONB NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  expires_at  TIMESTAMPTZ NOT NULL DEFAULT (now() + INTERVAL '24 hours')
);

-- Index for efficient expired-entry cleanup
CREATE INDEX idx_scan_cache_expires ON scan_cache (expires_at);

-- RLS: this table is only accessed via service_role (admin client) in the API route.
-- Enable RLS but add no public policies — anon/authenticated cannot touch it.
ALTER TABLE scan_cache ENABLE ROW LEVEL SECURITY;

-- Service-role bypass: the admin client uses the service_role key which has
-- bypassrls, so no explicit policy is needed for server-side access.


-- ===== 20261231000000_storage_limits_and_cleanup.sql =====
-- Enforce 1 MB storage file-size caps and extend daily cleanup to purge
-- orphaned passengers and expired scan_cache rows.

-- 1. Tighten Storage bucket file size limits from 10 MB to 1 MB
UPDATE storage.buckets
SET file_size_limit = 1048576
WHERE id IN ('secure_uploads', 'company-assets');

-- 2. Index trip_passengers(passenger_id) so orphan cleanup uses an index scan
CREATE INDEX IF NOT EXISTS idx_trip_passengers_passenger_id
  ON public.trip_passengers (passenger_id);

-- 3. Extend daily pg_cron cleanup function (runs at 00:00 UTC via existing schedule)
CREATE OR REPLACE FUNCTION public.delete_old_driver_trips()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  -- Delete trips older than 4 days (cascades to public.trip_passengers)
  DELETE FROM public.trips
  WHERE created_at < NOW() - INTERVAL '4 days';

  -- Remove orphaned passengers left behind after trips are deleted
  DELETE FROM public.passengers p
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.trip_passengers tp
    WHERE tp.passenger_id = p.id
  );

  -- Purge expired AI scan cache entries
  DELETE FROM public.scan_cache
  WHERE expires_at < NOW();
END;
$$;

-- Restrict SECURITY DEFINER cleanup function from anon/authenticated Data API callers
REVOKE ALL ON FUNCTION public.delete_old_driver_trips() FROM PUBLIC, anon, authenticated;


-- ===== 20261231100000_trip_date_cleanup_and_suspended_drivers.sql =====
-- 1. Keep trips until 4 days after the TRIP date (it was 4 days after creation,
--    which deleted trips booked in advance before they happened).
-- 2. Block suspended drivers in the database itself.
-- Safe to run more than once. Runs as one transaction.

CREATE OR REPLACE FUNCTION public.delete_old_driver_trips()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  -- Both must be over 4 days old, so a trip entered late with a past date is
  -- not removed the same night. Dates are Saudi dates.
  DELETE FROM public.trips
  WHERE trip_date < (NOW() AT TIME ZONE 'Asia/Riyadh')::date - 4
    AND created_at < NOW() - INTERVAL '4 days';

  -- Remove passengers left without any trip
  DELETE FROM public.passengers p
  WHERE NOT EXISTS (
    SELECT 1 FROM public.trip_passengers tp WHERE tp.passenger_id = p.id
  );

  -- Remove expired AI scan results
  DELETE FROM public.scan_cache WHERE expires_at < NOW();
END;
$$;

REVOKE ALL ON FUNCTION public.delete_old_driver_trips() FROM PUBLIC, anon, authenticated;

-- True when the signed-in user is a suspended driver
CREATE OR REPLACE FUNCTION public.is_suspended_driver()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.drivers
    WHERE auth_user_id = auth.uid() AND status = 'suspended'
  );
$$;

REVOKE ALL ON FUNCTION public.is_suspended_driver() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_suspended_driver() TO authenticated, service_role;

-- RESTRICTIVE policies are required on top of the existing ones
DO $$
DECLARE
  tbl text;
BEGIN
  FOREACH tbl IN ARRAY ARRAY['trips', 'trip_passengers', 'passengers',
    'vehicles', 'vehicle_inspections', 'documents', 'messages']
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS block_suspended_drivers ON public.%I', tbl);
    EXECUTE format(
      'CREATE POLICY block_suspended_drivers ON public.%I AS RESTRICTIVE FOR ALL TO authenticated '
      'USING (NOT (SELECT public.is_suspended_driver())) '
      'WITH CHECK (NOT (SELECT public.is_suspended_driver()))', tbl);
  END LOOP;
END $$;


-- ===== Extras needed on a new project =====

-- Bucket for the company logo and stamp (no migration creates it)
INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('company-assets', 'company-assets', true, 1048576)
ON CONFLICT (id) DO UPDATE SET public = true, file_size_limit = 1048576;

-- New Supabase projects may not give the API access to new tables automatically.
-- Row Level Security still decides which rows a signed-in user can reach.
GRANT USAGE ON SCHEMA public TO authenticated, service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated, service_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated, service_role;

-- The scan cache is for the server only
REVOKE ALL ON public.scan_cache FROM anon, authenticated;

-- Signed-in users may read profiles but never change them, so a driver cannot
-- make themselves an admin. The app only edits profiles from the server.
REVOKE INSERT, UPDATE, DELETE ON public.profiles FROM anon, authenticated;

COMMIT;

-- ===== First admin: ONLY if you are not importing the old data (supabase/move) =====
-- 1. Authentication > Users > Add user (tick "Auto Confirm User").
-- 2. Put that email below, remove the leading dashes and run it:
-- INSERT INTO public.profiles (id, role, full_name)
-- SELECT id, 'admin', 'Admin' FROM auth.users WHERE email = 'YOUR-ADMIN-EMAIL';
