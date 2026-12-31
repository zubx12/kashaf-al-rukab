-- Run in the NEW project, after new-project-setup.sql.
-- Run it once with the drivers export, then once with the trips export.
-- Everything is saved, or (if there is any error) nothing is.
DO $import$
DECLARE
  -- Replace PASTE_HERE with the export text. Keep the single quotes.
  raw  text := 'PASTE_HERE';
  data jsonb;
  tbl  text;
  cols text;
  n    bigint;
BEGIN
  IF length(raw) < 50 THEN
    RAISE EXCEPTION 'Paste the export text in place of PASTE_HERE first.';
  END IF;
  data := convert_from(decode(raw, 'base64'), 'UTF8')::jsonb;

  IF data->>'part' = 'drivers' THEN
    IF EXISTS (SELECT 1 FROM public.drivers) THEN
      RAISE EXCEPTION 'This project already has drivers. Nothing was changed.';
    END IF;
    IF jsonb_array_length(data->'public.company_settings') > 0 THEN
      DELETE FROM public.company_settings;
    END IF;
  END IF;

  FOREACH tbl IN ARRAY ARRAY[
    'auth.users', 'auth.identities', 'public.profiles', 'public.vehicles',
    'public.drivers', 'public.company_settings', 'public.clients',
    'public.bookings', 'public.contracts', 'public.quotes',
    'public.vehicle_inspections', 'public.messages', 'public.reminders',
    'public.trips', 'public.passengers', 'public.trip_passengers']
  LOOP
    CONTINUE WHEN coalesce(jsonb_array_length(data->tbl), 0) = 0;

    -- Columns present in both projects, without automatically calculated ones
    SELECT string_agg(quote_ident(c.column_name), ', ') INTO cols
    FROM information_schema.columns c
    WHERE c.table_schema = split_part(tbl, '.', 1)
      AND c.table_name = split_part(tbl, '.', 2)
      AND c.is_generated = 'NEVER'
      AND (data->tbl->0) ? c.column_name::text;

    -- Stop rather than silently drop a column the new project does not have
    IF tbl LIKE 'public.%' AND EXISTS (
      SELECT 1 FROM jsonb_object_keys(data->tbl->0) k
      WHERE NOT EXISTS (
        SELECT 1 FROM information_schema.columns c
        WHERE c.table_schema = split_part(tbl, '.', 1)
          AND c.table_name = split_part(tbl, '.', 2)
          AND c.column_name = k)
    ) THEN
      RAISE EXCEPTION '% has a column the new project does not have. Nothing was changed.', tbl;
    END IF;

    EXECUTE format('INSERT INTO %s (%s) SELECT %s FROM jsonb_populate_recordset(NULL::%s, $1)',
                   tbl, cols, cols, tbl) USING data->tbl;
    GET DIAGNOSTICS n = ROW_COUNT;
    IF n <> jsonb_array_length(data->tbl) THEN
      RAISE EXCEPTION '% copied % of % rows', tbl, n, jsonb_array_length(data->tbl);
    END IF;
  END LOOP;

  IF data->>'part' = 'drivers' THEN
    -- Continue the old trip and booking numbers
    PERFORM setval('public.trips_trip_number_seq', (data->>'last_trip_number')::bigint);
    PERFORM setval('public.bookings_booking_number_seq', (data->>'last_booking_number')::bigint);
    -- Logo and stamp stored in the old project cannot load while it is blocked,
    -- so use the copies that ship with the app.
    UPDATE public.company_settings SET logo_url = '/logo.jpeg' WHERE logo_url LIKE 'http%';

    UPDATE public.company_settings SET stamp_url = '/company_stamp_new.png' WHERE stamp_url LIKE 'http%';
    -- The old project had no saved settings: use the details the app was
    -- already printing (DEFAULT_SETTINGS in lib/company-settings.ts).
    IF coalesce(jsonb_array_length(data->'public.company_settings'), 0) = 0 THEN
      UPDATE public.company_settings SET
        name_ar = 'مؤسسة ماهر السفر للنقل', name_en = 'Maher Transport',
        license_number = '35/00002393', cr_number = '7031314748',
        contact_phone = '+966 50 797 5123',
        logo_url = '/logo.jpeg', stamp_url = '/company_stamp_new.png'
      WHERE id = 'default';
    END IF;
  END IF;
END
$import$;

SELECT
  (SELECT count(*) FROM public.drivers)  AS drivers,
  (SELECT count(*) FROM public.vehicles) AS vehicles,
  (SELECT count(*) FROM auth.users)      AS logins,
  (SELECT count(*) FROM public.profiles WHERE role = 'admin') AS admins,
  (SELECT count(*) FROM public.trips)    AS trips;
