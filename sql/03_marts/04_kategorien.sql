-- 1 Zeile pro Produktkategorie. Für Sortimentsvergleiche: Stück, Umsatz, Anteile, Ränge, Preis, Bewertung, Lieferprobleme.
WITH katalog AS (
    SELECT category AS kategorie, min(category_pt) AS kategorie_pt, count(*) AS anzahl_produkte
    FROM intermediate.int_products
    GROUP BY category
),
verkauf AS (
    SELECT
        kategorie,
        count(DISTINCT produkt_id)                  AS anzahl_produkte_verkauft,
        count(*)                                    AS verkaufte_stueck,
        count(DISTINCT bestellung_id)               AS anzahl_bestellungen,
        count(DISTINCT kunden_id)                   AS anzahl_kunden,
        sum(preis)                                  AS warenwert,
        sum(fracht)                                 AS fracht,
        sum(umsatz)                                 AS umsatz,
        avg(preis)                                  AS durchschnittspreis,
        avg(bewertung)                              AS durchschnittliche_bewertung,
        avg(CASE WHEN bewertung IS NOT NULL THEN (bewertung <= 2)::INT END) * 100 AS anteil_schlecht,
        avg(ist_verspaetet::INT) * 100              AS anteil_verspaetet
    FROM marts.bestellpositionen
    WHERE ist_gueltig
    GROUP BY kategorie
)
SELECT
    k.kategorie,                                                                            -- Produktkategorie (englisch)
    k.kategorie_pt,                                                                         -- Produktkategorie im Original (portugiesisch)
    k.anzahl_produkte                                       AS anzahl_produkte,             -- Produkte im Katalog
    coalesce(v.anzahl_produkte_verkauft, 0)                 AS anzahl_produkte_verkauft,    -- Produkte mit mindestens einem Verkauf
    coalesce(v.verkaufte_stueck, 0)                         AS verkaufte_stueck,            -- Verkaufte Stück (gültige Bestellungen)
    coalesce(v.anzahl_bestellungen, 0)                      AS anzahl_bestellungen,         -- Bestellungen mit mindestens einem Produkt der Kategorie
    coalesce(v.anzahl_kunden, 0)                            AS anzahl_kunden,               -- Verschiedene Käufer der Kategorie
    coalesce(v.warenwert, 0)                                AS warenwert,                   -- Summe der Artikelpreise (R$)
    coalesce(v.fracht, 0)                                   AS fracht,                      -- Summe der Frachtkosten (R$)
    coalesce(v.umsatz, 0)                                   AS umsatz,                      -- Warenwert + Fracht (R$)
    round(coalesce(v.umsatz, 0) / sum(v.umsatz) OVER () * 100, 2)                       AS umsatzanteil_prozent,  -- Anteil am Gesamtumsatz (%)
    round(coalesce(v.verkaufte_stueck, 0) / sum(v.verkaufte_stueck) OVER () * 100, 2)   AS stueckanteil_prozent,  -- Anteil an allen verkauften Stück (%)
    rank() OVER (ORDER BY coalesce(v.umsatz, 0) DESC)                   AS umsatz_rang,     -- 1 = umsatzstärkste Kategorie
    rank() OVER (ORDER BY coalesce(v.verkaufte_stueck, 0) DESC)         AS stueck_rang,     -- 1 = meistverkaufte Kategorie
    round(v.durchschnittspreis, 2)                          AS durchschnittspreis,          -- Durchschnittlicher Artikelpreis (R$)
    round(v.durchschnittliche_bewertung, 2)                 AS durchschnittliche_bewertung, -- Mittlere Sternebewertung
    round(v.anteil_schlecht, 1)                             AS anteil_schlecht_bewertet_prozent,  -- Anteil bewerteter Stück mit 1-2 Sternen (%)
    round(v.anteil_verspaetet, 1)                           AS anteil_verspaetet_prozent    -- Anteil zugestellter Stück, die zu spät kamen (%)
FROM katalog        k
LEFT JOIN verkauf   v USING (kategorie)
