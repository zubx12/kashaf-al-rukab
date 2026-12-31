-- Run ALL of this in the OLD project. Reads only, changes nothing.
-- Exports the current trips and their passengers (with passport numbers).
-- Tables that do not exist in the old project are skipped.
-- PRIVATE: the result holds personal data. Never share it.
DO $export$
DECLARE
  tbl  text;
  rows jsonb;
  data jsonb := '{"part": "trips"}';
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'public.trips', 'public.trip_passengers']
  LOOP
    CONTINUE WHEN to_regclass(tbl) IS NULL;
    EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t)), ''[]'') FROM %s t', tbl) INTO rows;
    data := data || jsonb_build_object(tbl, rows);
  END LOOP;

  SELECT coalesce(jsonb_agg(to_jsonb(p)), '[]') INTO rows FROM public.passengers p
  WHERE EXISTS (SELECT 1 FROM public.trip_passengers tp WHERE tp.passenger_id = p.id);
  data := data || jsonb_build_object('public.passengers', rows);

  PERFORM set_config('move.export',
    translate(encode(convert_to(data::text, 'UTF8'), 'base64'), E'\n', ''), true);
END
$export$;

SELECT current_setting('move.export') AS export_data;
