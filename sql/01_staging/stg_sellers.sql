-- Verkäufer. Für die Ziel-Tabellen wird nur der Bundesstaat gebraucht, die Freitext-Städte bleiben unbereinigt.
SELECT
    trim(seller_id)                             AS seller_id,
    lpad(trim(seller_zip_code_prefix), 5, '0')  AS zip_prefix,
    upper(trim(seller_state))                   AS state
FROM raw.sellers
