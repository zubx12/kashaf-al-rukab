-- 1. Keep trips until 4 days after the TRIP date (it was 4 days after creation,
--    which deleted trips booked in advance before they happened).
-- 2. Block suspended drivers in the database itself.
-- Safe to run more than once. Runs as one transaction.
BEGIN;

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

COMMIT;
