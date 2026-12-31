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
