-- Plausibilitätsregeln je Bestellung: Fälle, die logisch nicht stimmen können (z.B. versendet vor dem Kauf).
-- Die Bestellungen bleiben drin und werden in marts.bestellungen mit ist_zu_pruefen / pruefgruende gekennzeichnet.
WITH regeln AS (
    SELECT
        o.order_id,
        [
            -- Reihenfolge der Zeitstempel: Kauf -> Freigabe -> Versand -> Zustellung
            CASE WHEN o.delivered_carrier_ts  < o.purchase_ts          THEN 'versand_vor_kauf' END,
            CASE WHEN o.delivered_carrier_ts  < o.approved_ts          THEN 'versand_vor_freigabe' END,
            CASE WHEN o.delivered_customer_ts < o.purchase_ts          THEN 'zustellung_vor_kauf' END,
            CASE WHEN o.delivered_customer_ts < o.approved_ts          THEN 'zustellung_vor_freigabe' END,
            CASE WHEN o.delivered_customer_ts < o.delivered_carrier_ts THEN 'zustellung_vor_versand' END,

            -- Status passt nicht zu den Zeitstempeln
            CASE WHEN o.order_status = 'delivered' AND o.delivered_customer_ts IS NULL THEN 'zugestellt_ohne_zustelldatum' END,
            CASE WHEN o.order_status = 'delivered' AND o.delivered_carrier_ts  IS NULL THEN 'zugestellt_ohne_versanddatum' END,
            CASE WHEN o.order_status = 'delivered' AND o.approved_ts           IS NULL THEN 'zugestellt_ohne_freigabe' END,
            CASE WHEN o.order_status <> 'delivered' AND o.delivered_customer_ts IS NOT NULL THEN 'zustelldatum_ohne_status_zugestellt' END,

            -- Bestellung ohne Inhalt oder ohne Zahlung
            CASE WHEN o.order_status NOT IN ('canceled', 'unavailable')
                  AND NOT EXISTS (SELECT 1 FROM staging.stg_order_items i WHERE i.order_id = o.order_id)
                 THEN 'gueltig_ohne_positionen' END,
            CASE WHEN NOT EXISTS (SELECT 1 FROM staging.stg_order_payments p WHERE p.order_id = o.order_id)
                 THEN 'ohne_zahlung' END
        ] AS kandidaten
    FROM staging.stg_orders o
)
SELECT
    order_id,
    list_filter(kandidaten, lambda x: x IS NOT NULL) AS check_reasons
FROM regeln
