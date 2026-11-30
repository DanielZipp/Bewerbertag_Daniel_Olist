-- Kunden je Bestellung. customer_unique_id identifiziert die Person über mehrere Bestellungen hinweg.
-- PLZ-Präfix bleibt Text (führende Nullen), Städte klein und ohne Akzente.
SELECT
    trim(customer_id)                               AS customer_id,
    trim(customer_unique_id)                        AS customer_unique_id,
    lpad(trim(customer_zip_code_prefix), 5, '0')    AS zip_prefix,
    trim(strip_accents(lower(customer_city)))       AS city,
    upper(trim(customer_state))                     AS state
FROM raw.customers
