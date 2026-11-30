-- Koordinaten je PLZ-Präfix (~1 Mio. Punkte für ~19.000 Präfixe). Punkte außerhalb Brasiliens werden markiert.
SELECT
    lpad(trim(geolocation_zip_code_prefix), 5, '0')     AS zip_prefix,
    CAST(geolocation_lat AS DOUBLE)                     AS lat,
    CAST(geolocation_lng AS DOUBLE)                     AS lng,
    CAST(geolocation_lat AS DOUBLE) BETWEEN -34 AND 6
        AND CAST(geolocation_lng AS DOUBLE) BETWEEN -74 AND -34 AS is_in_brazil
FROM raw.geolocation
