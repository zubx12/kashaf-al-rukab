-- Run ALL of this in the OLD project. Reads only, changes nothing.
-- Exports logins (with password hashes), drivers, vehicles, settings and bookings.
-- Tables that do not exist in the old project are skipped.
-- PRIVATE: the result holds personal data. Never share it.
DO $export$
DECLARE
  tbl  text;
  rows jsonb;
  num  bigint;
  data jsonb := '{"part": "drivers"}';
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'auth.users', 'auth.identities', 'public.profiles', 'public.vehicles',
    'public.drivers', 'public.company_settings', 'public.clients',
    'public.bookings', 'public.contracts', 'public.quotes',
    'public.vehicle_inspections', 'public.messages', 'public.reminders']
  LOOP
    CONTINUE WHEN to_regclass(tbl) IS NULL;
    EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t)), ''[]'') FROM %s t', tbl) INTO rows;
    data := data || jsonb_build_object(tbl, rows);
  END LOOP;

  SELECT last_value INTO num FROM public.trips_trip_number_seq;
  data := data || jsonb_build_object('last_trip_number', num);
  SELECT last_value INTO num FROM public.bookings_booking_number_seq;
  data := data || jsonb_build_object('last_booking_number', num);

  PERFORM set_config('move.export',
    translate(encode(convert_to(data::text, 'UTF8'), 'base64'), E'\n', ''), true);
END
$export$;

SELECT current_setting('move.export') AS export_data;
