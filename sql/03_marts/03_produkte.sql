-- 1 Zeile pro Produkt. Für Sortimentsvergleiche: Verkaufszahlen, Umsatz, Preis, Bewertung, Top-10/20-%-Kennzeichen.
-- Kennzahlen zählen nur gültige Bestellungen, Produkte ohne Verkauf bleiben mit 0 drin.
WITH verkauf AS (
    SELECT
        produkt_id,
        count(*)                        AS verkaufte_stueck,
        count(DISTINCT bestellung_id)   AS anzahl_bestellungen,
        count(DISTINCT kunden_id)       AS anzahl_kunden,
        sum(preis)                      AS warenwert,
        sum(fracht)                     AS fracht,
        sum(umsatz)                     AS umsatz,
        avg(preis)                      AS durchschnittspreis,
        avg(fracht)                     AS durchschnittliche_fracht,
        avg(bewertung)                  AS durchschnittliche_bewertung,
        count(bewertung)                AS anzahl_bewertungen,
        min(bestellzeitpunkt)           AS erster_verkauf,
        max(bestellzeitpunkt)           AS letzter_verkauf
    FROM marts.bestellpositionen
    WHERE ist_gueltig
    GROUP BY produkt_id
),
rangiert AS (
    SELECT
        *,
        rank()      OVER (ORDER BY umsatz DESC)             AS umsatz_rang,
        rank()      OVER (ORDER BY verkaufte_stueck DESC)   AS stueck_rang,
        cume_dist() OVER (ORDER BY umsatz DESC)             AS umsatz_perzentil,
        umsatz / sum(umsatz) OVER () * 100                  AS umsatzanteil
    FROM verkauf
)
SELECT
    p.product_id                                    AS produkt_id,                      -- Schlüssel des Produkts
    p.category                                      AS kategorie,                       -- Produktkategorie (englisch)
    p.category_pt                                   AS kategorie_pt,                    -- Produktkategorie im Original (portugiesisch)

    -- Verkauf
    coalesce(v.verkaufte_stueck, 0)                 AS verkaufte_stueck,                -- Verkaufte Stück (gültige Bestellungen)
    coalesce(v.anzahl_bestellungen, 0)              AS anzahl_bestellungen,             -- Anzahl Bestellungen mit diesem Produkt
    coalesce(v.anzahl_kunden, 0)                    AS anzahl_kunden,                   -- Anzahl verschiedener Käufer
    coalesce(v.warenwert, 0)                        AS warenwert,                       -- Summe der Artikelpreise (R$)
    coalesce(v.fracht, 0)                           AS fracht,                          -- Summe der Frachtkosten (R$)
    coalesce(v.umsatz, 0)                           AS umsatz,                          -- Warenwert + Fracht (R$)
    round(coalesce(v.umsatzanteil, 0), 4)           AS umsatzanteil_prozent,            -- Anteil am Gesamtumsatz aller Produkte (%)
    v.umsatz_rang,                                                                          -- 1 = umsatzstärkstes Produkt, NULL = nie verkauft
    v.stueck_rang,                                                                          -- 1 = meistverkauftes Produkt, NULL = nie verkauft
    coalesce(v.umsatz_perzentil <= 0.1, false)      AS ist_top_10_prozent,              -- Gehört zu den 10 % umsatzstärksten verkauften Produkten
    coalesce(v.umsatz_perzentil <= 0.2, false)      AS ist_top_20_prozent,              -- Gehört zu den 20 % umsatzstärksten verkauften Produkten

    -- Preis und Bewertung
    round(v.durchschnittspreis, 2)                  AS durchschnittspreis,              -- Durchschnittlicher Artikelpreis (R$)
    round(v.durchschnittliche_fracht, 2)            AS durchschnittliche_fracht,        -- Durchschnittliche Fracht je Stück (R$)
    round(v.fracht / nullif(v.warenwert, 0), 3)     AS frachtquote,                     -- Fracht im Verhältnis zum Warenwert (0.25 = 25 %)
    round(v.durchschnittliche_bewertung, 2)         AS durchschnittliche_bewertung,     -- Mittlere Sternebewertung der Bestellungen mit diesem Produkt
    coalesce(v.anzahl_bewertungen, 0)               AS anzahl_bewertungen,              -- Anzahl verkaufter Stück mit Bewertung
    v.erster_verkauf,                                                                       -- Zeitpunkt des ersten Verkaufs
    v.letzter_verkauf,                                                                      -- Zeitpunkt des letzten Verkaufs

    -- Stammdaten
    p.weight_g                                      AS gewicht_g,                       -- Gewicht in Gramm
    p.length_cm                                     AS laenge_cm,                       -- Länge in cm
    p.height_cm                                     AS hoehe_cm,                        -- Höhe in cm
    p.width_cm                                      AS breite_cm,                       -- Breite in cm
    p.photos_qty                                    AS anzahl_fotos                     -- Anzahl Produktfotos im Shop

FROM intermediate.int_products  p
LEFT JOIN rangiert              v ON v.produkt_id = p.product_id
