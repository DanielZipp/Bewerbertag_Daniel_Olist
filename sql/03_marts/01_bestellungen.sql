-- 1 Zeile pro Bestellung. Für Kampagnenerfolg: Umsatz über Zeit, Neu- vs. Bestandskunde, Lieferung, Bewertung, Zahlungsart.
-- Umsatz = Warenwert + Fracht und nur für gültige Bestellungen (storniert/nicht verfügbar -> umsatz = 0, bestellwert bleibt sichtbar).
WITH basis AS (
    SELECT
        o.*,
        c.customer_unique_id,
        c.city,
        c.state,
        c.zip_prefix,
        o.order_status NOT IN ('canceled', 'unavailable') AS is_valid
    FROM staging.stg_orders         o
    LEFT JOIN staging.stg_customers c USING (customer_id)
)
SELECT
    b.order_id                                                      AS bestellung_id,           -- Schlüssel der Bestellung
    b.customer_unique_id                                            AS kunden_id,               -- Person (customer_unique_id), Schlüssel zu marts.kunden

    -- Status
    CASE b.order_status
        WHEN 'delivered'   THEN 'zugestellt'
        WHEN 'shipped'     THEN 'versendet'
        WHEN 'invoiced'    THEN 'abgerechnet'
        WHEN 'processing'  THEN 'in_bearbeitung'
        WHEN 'approved'    THEN 'freigegeben'
        WHEN 'created'     THEN 'angelegt'
        WHEN 'canceled'    THEN 'storniert'
        WHEN 'unavailable' THEN 'nicht_verfuegbar'
        ELSE b.order_status
    END                                                             AS bestellstatus,           -- Status laut Shop (deutsch)
    b.is_valid                                                      AS ist_gueltig,             -- false bei storniert/nicht_verfuegbar, zählt dann nicht zum Umsatz
    len(f.check_reasons) > 0                                        AS ist_zu_pruefen,          -- Daten unplausibel (z.B. Versand vor Kauf), Gründe in pruefgruende
    nullif(array_to_string(f.check_reasons, ', '), '')              AS pruefgruende,            -- Kommagetrennte Liste der verletzten Plausibilitätsregeln

    -- Zeit
    b.purchase_ts                                                   AS bestellzeitpunkt,        -- Zeitpunkt des Kaufs
    CAST(b.purchase_ts AS DATE)                                     AS bestelldatum,            -- Kaufdatum
    CAST(date_trunc('month', b.purchase_ts) AS DATE)                AS bestellmonat,            -- Erster Tag des Kaufmonats, zum Gruppieren
    isodow(b.purchase_ts)                                           AS wochentag_nr,            -- 1 = Montag ... 7 = Sonntag
    hour(b.purchase_ts)                                             AS stunde,                  -- Uhrzeit des Kaufs (0-23)

    -- Kunde (Adresse zum Zeitpunkt dieser Bestellung)
    b.state                                                         AS bundesstaat,             -- Bundesstaat der Lieferadresse
    b.city                                                          AS stadt,                   -- Stadt der Lieferadresse
    b.zip_prefix                                                    AS plz_praefix,             -- Erste 5 Stellen der PLZ
    CASE WHEN b.is_valid THEN row_number() OVER (
        PARTITION BY b.customer_unique_id, b.is_valid ORDER BY b.purchase_ts, b.order_id
    ) END                                                           AS bestellnummer_kunde,     -- Wievielte gültige Bestellung der Person (1 = Erstkauf), NULL bei ungültigen
    CASE WHEN b.is_valid THEN row_number() OVER (
        PARTITION BY b.customer_unique_id, b.is_valid ORDER BY b.purchase_ts, b.order_id
    ) = 1 ELSE false END                                            AS ist_erstbestellung,      -- true = Neukunde mit dieser Bestellung

    -- Warenkorb und Umsatz
    coalesce(t.items_count, 0)                                      AS anzahl_artikel,          -- Anzahl Stück
    coalesce(t.distinct_products, 0)                                AS anzahl_produkte,         -- Anzahl verschiedener Produkte
    coalesce(t.goods_value, 0)                                      AS warenwert,               -- Summe der Artikelpreise (R$)
    coalesce(t.freight_value, 0)                                    AS fracht,                  -- Summe der Frachtkosten (R$)
    coalesce(t.order_value, 0)                                      AS bestellwert,             -- Warenwert + Fracht (R$), auch für ungültige Bestellungen
    CASE WHEN b.is_valid THEN coalesce(t.order_value, 0) ELSE 0 END AS umsatz,                  -- Warenwert + Fracht (R$), 0 bei ungültigen Bestellungen

    -- Lieferung (NULL, solange nicht zugestellt)
    b.delivered_customer_ts                                         AS zugestellt_am,           -- Zeitpunkt der Zustellung
    CAST(b.estimated_delivery_ts AS DATE)                           AS zustellung_zugesagt,     -- Beim Kauf zugesagtes Lieferdatum
    round(date_diff('second', b.purchase_ts, b.delivered_customer_ts) / 86400.0, 1) AS lieferdauer_tage,  -- Tage vom Kauf bis zur Zustellung
    date_diff('day', CAST(b.estimated_delivery_ts AS DATE),
                     CAST(b.delivered_customer_ts AS DATE))         AS verspaetung_tage,        -- >0 = Tage zu spät, <0 = Tage zu früh
    date_diff('day', CAST(b.estimated_delivery_ts AS DATE),
                     CAST(b.delivered_customer_ts AS DATE)) > 0     AS ist_verspaetet,          -- true = nach dem zugesagten Datum zugestellt

    -- Zahlung
    p.main_payment_type                                             AS zahlungsart,             -- Zahlungsart mit dem höchsten Betrag
    coalesce(p.used_voucher, false)                                 AS gutschein_genutzt,       -- Mindestens ein Teil mit Gutschein bezahlt
    p.max_installments                                              AS raten,                   -- Anzahl Raten (1 = Einmalzahlung)
    p.total_paid                                                    AS bezahlt,                 -- Summe aller Zahlungen (R$)

    -- Bewertung
    r.review_score                                                  AS bewertung,               -- 1-5 Sterne, NULL = keine Bewertung
    r.review_score <= 2                                             AS ist_schlecht_bewertet,   -- true bei 1-2 Sternen
    coalesce(r.has_comment, false)                                  AS bewertung_mit_kommentar  -- Bewertung enthält einen Freitext

FROM basis                                  b
LEFT JOIN intermediate.int_order_totals     t USING (order_id)
LEFT JOIN intermediate.int_order_payments   p USING (order_id)
LEFT JOIN intermediate.int_order_reviews    r USING (order_id)
LEFT JOIN intermediate.int_order_flags      f USING (order_id)
