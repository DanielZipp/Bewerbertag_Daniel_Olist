-- Joins verlieren oder vervielfachen keine Zeilen: Jede Ziel-Tabelle hat so viele Zeilen wie ihre Quelle.
SELECT * FROM (
    SELECT 'bestellungen' AS tabelle,
           (SELECT count(*) FROM marts.bestellungen) AS zeilen,
           (SELECT count(*) FROM staging.stg_orders) AS erwartet
    UNION ALL
    SELECT 'bestellpositionen',
           (SELECT count(*) FROM marts.bestellpositionen),
           (SELECT count(*) FROM staging.stg_order_items)
    UNION ALL
    SELECT 'produkte',
           (SELECT count(*) FROM marts.produkte),
           (SELECT count(*) FROM staging.stg_products)
    UNION ALL
    SELECT 'kategorien',
           (SELECT count(*) FROM marts.kategorien),
           (SELECT count(DISTINCT category) FROM intermediate.int_products)
    UNION ALL
    SELECT 'kunden',
           (SELECT count(*) FROM marts.kunden),
           (SELECT count(DISTINCT customer_unique_id) FROM staging.stg_customers)
)
WHERE zeilen <> erwartet
