-- Eine Koordinate je PLZ-Präfix: Median aller Punkte in Brasilien (robust gegen einzelne Ausreißer).
SELECT
    zip_prefix,
    median(lat)     AS lat,
    median(lng)     AS lng
FROM staging.stg_geolocation
WHERE is_in_brazil
GROUP BY zip_prefix
