-- Der Gesamtumsatz ist in allen Ziel-Tabellen gleich und entspricht Preis + Fracht der gültigen Bestellungen in staging.
WITH quelle AS (
    SELECT sum(i.price + i.freight_value) AS umsatz
    FROM staging.stg_order_items i
    JOIN staging.stg_orders o USING (order_id)
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
marts AS (
    SELECT 'bestellungen' AS tabelle, sum(umsatz) AS umsatz FROM marts.bestellungen
    UNION ALL SELECT 'bestellpositionen', sum(umsatz) FROM marts.bestellpositionen
    UNION ALL SELECT 'produkte',          sum(umsatz) FROM marts.produkte
    UNION ALL SELECT 'kategorien',        sum(umsatz) FROM marts.kategorien
    UNION ALL SELECT 'kunden',            sum(umsatz) FROM marts.kunden
)
SELECT m.tabelle, m.umsatz, q.umsatz AS erwartet
FROM marts m CROSS JOIN quelle q
WHERE m.umsatz <> q.umsatz
