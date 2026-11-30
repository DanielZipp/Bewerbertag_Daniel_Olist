-- 1 Zeile pro Person (customer_unique_id). Für Zielgruppen-Selektion: Wohnort, Kaufverhalten, Umsatzsegment, Präferenzen.
-- Kennzahlen zählen nur gültige Bestellungen. Stichtag für "Tage seit letzter Bestellung" ist der Tag nach der letzten Bestellung im Datensatz.
WITH letzte_adresse AS (
    SELECT kunden_id, stadt, bundesstaat, plz_praefix
    FROM marts.bestellungen
    QUALIFY row_number() OVER (PARTITION BY kunden_id ORDER BY bestellzeitpunkt DESC, bestellung_id DESC) = 1
),
alle AS (
    SELECT kunden_id, count(*) FILTER (WHERE NOT ist_gueltig) AS anzahl_ungueltig
    FROM marts.bestellungen
    GROUP BY kunden_id
),
gueltig AS (
    SELECT
        *,
        date_diff('day',
            lag(bestellzeitpunkt) OVER (PARTITION BY kunden_id ORDER BY bestellzeitpunkt),
            bestellzeitpunkt)                       AS tage_seit_vorheriger
    FROM marts.bestellungen
    WHERE ist_gueltig
),
kennzahlen AS (
    SELECT
        kunden_id,
        count(*)                                    AS anzahl_bestellungen,
        min(bestellzeitpunkt)                       AS erste_bestellung,
        max(bestellzeitpunkt)                       AS letzte_bestellung,
        sum(umsatz)                                 AS umsatz,
        sum(warenwert)                              AS warenwert,
        sum(fracht)                                 AS fracht,
        avg(umsatz)                                 AS durchschnittlicher_bestellwert,
        sum(anzahl_artikel)                         AS anzahl_artikel,
        avg(tage_seit_vorheriger)                   AS tage_zwischen_bestellungen,
        avg(bewertung)                              AS durchschnittliche_bewertung,
        arg_max(bewertung, bestellzeitpunkt) FILTER (WHERE bewertung IS NOT NULL) AS letzte_bewertung,
        coalesce(bool_or(ist_schlecht_bewertet), false)    AS hat_schlecht_bewertet,
        coalesce(bool_or(ist_verspaetet), false)           AS hatte_verspaetung,
        bool_or(gutschein_genutzt)                  AS hat_gutschein_genutzt,
        mode(zahlungsart)                           AS bevorzugte_zahlungsart
    FROM gueltig
    GROUP BY kunden_id
),
kategorien AS (
    SELECT
        kunden_id,
        arg_max(kategorie, kategorie_umsatz)        AS lieblingskategorie,
        count(*)                                    AS anzahl_kategorien
    FROM (
        SELECT kunden_id, kategorie, sum(umsatz) AS kategorie_umsatz
        FROM marts.bestellpositionen
        WHERE ist_gueltig
        GROUP BY kunden_id, kategorie
    )
    GROUP BY kunden_id
),
stichtag AS (
    SELECT CAST(max(bestellzeitpunkt) AS DATE) + 1 AS stichtag
    FROM marts.bestellungen
    WHERE ist_gueltig
),
bewertet AS (
    SELECT
        k.*,
        date_diff('day', CAST(k.letzte_bestellung AS DATE), s.stichtag)   AS tage_seit_letzter_bestellung,
        cume_dist() OVER (ORDER BY k.umsatz DESC)                           AS umsatz_perzentil
    FROM kennzahlen k
    CROSS JOIN stichtag s
)
SELECT
    a.kunden_id,                                                                            -- Person (customer_unique_id)

    -- Wohnort (Adresse der letzten Bestellung)
    a.bundesstaat,                                                                          -- Bundesstaat (Kürzel, z.B. SP)
    a.stadt,                                                                                -- Stadt
    a.plz_praefix,                                                                          -- Erste 5 Stellen der PLZ
    g.lat                                               AS breitengrad,                     -- Breitengrad des PLZ-Gebiets
    g.lng                                               AS laengengrad,                     -- Längengrad des PLZ-Gebiets

    -- Kaufverhalten
    coalesce(b.anzahl_bestellungen, 0)                  AS anzahl_bestellungen,             -- Gültige Bestellungen
    coalesce(b.anzahl_bestellungen, 0) > 0              AS hat_gekauft,                     -- false = nur stornierte/nicht verfügbare Bestellungen
    coalesce(b.anzahl_bestellungen, 0) > 1              AS ist_wiederkaeufer,               -- Mehr als eine gültige Bestellung
    x.anzahl_ungueltig                                  AS anzahl_ungueltige_bestellungen,  -- Stornierte oder nicht verfügbare Bestellungen
    b.erste_bestellung,                                                                     -- Zeitpunkt der ersten gültigen Bestellung
    b.letzte_bestellung,                                                                    -- Zeitpunkt der letzten gültigen Bestellung
    b.tage_seit_letzter_bestellung,                                                         -- Tage zwischen letzter Bestellung und Stichtag
    date_diff('day', b.erste_bestellung, b.letzte_bestellung) AS kundendauer_tage,          -- Tage zwischen erster und letzter Bestellung
    round(b.tage_zwischen_bestellungen, 1)              AS tage_zwischen_bestellungen,      -- Mittlerer Abstand zwischen Bestellungen (nur Wiederkäufer)
    coalesce(b.umsatz, 0)                               AS umsatz,                          -- Warenwert + Fracht aller gültigen Bestellungen (R$)
    coalesce(b.warenwert, 0)                            AS warenwert,                       -- Summe der Artikelpreise (R$)
    coalesce(b.fracht, 0)                               AS fracht,                          -- Summe der Frachtkosten (R$)
    round(b.durchschnittlicher_bestellwert, 2)          AS durchschnittlicher_bestellwert,  -- Umsatz je Bestellung (R$)
    coalesce(b.anzahl_artikel, 0)                       AS anzahl_artikel,                  -- Gekaufte Stück insgesamt

    -- Segmente
    CASE
        WHEN b.kunden_id IS NULL          THEN 'Kein Kauf'
        WHEN b.umsatz_perzentil <= 0.1    THEN 'Top 10 %'
        WHEN b.umsatz_perzentil <= 0.2    THEN 'Top 10-20 %'
        ELSE 'Übrige 80 %'
    END                                                 AS umsatz_segment,                  -- Umsatzklasse unter allen Käufern
    coalesce(b.umsatz_perzentil <= 0.1, false)          AS ist_top_10_prozent,              -- Gehört zu den 10 % umsatzstärksten Käufern
    coalesce(b.umsatz_perzentil <= 0.2, false)          AS ist_top_20_prozent,              -- Gehört zu den 20 % umsatzstärksten Käufern

    -- Präferenzen und Erfahrungen
    c.lieblingskategorie,                                                                   -- Kategorie mit dem meisten Umsatz der Person
    c.anzahl_kategorien,                                                                    -- Anzahl verschiedener gekaufter Kategorien
    b.bevorzugte_zahlungsart,                                                               -- Häufigste Zahlungsart
    coalesce(b.hat_gutschein_genutzt, false)            AS hat_gutschein_genutzt,           -- Mindestens einmal mit Gutschein bezahlt
    round(b.durchschnittliche_bewertung, 2)             AS durchschnittliche_bewertung,     -- Mittlere Sternebewertung
    b.letzte_bewertung,                                                                     -- Sterne der zuletzt bewerteten Bestellung
    coalesce(b.hat_schlecht_bewertet, false)            AS hat_schlecht_bewertet,           -- Mindestens eine Bewertung mit 1-2 Sternen
    coalesce(b.hatte_verspaetung, false)                AS hatte_verspaetung                -- Mindestens eine Lieferung kam zu spät

FROM letzte_adresse                     a
JOIN alle                               x USING (kunden_id)
LEFT JOIN bewertet                      b USING (kunden_id)
LEFT JOIN kategorien                    c USING (kunden_id)
LEFT JOIN intermediate.int_zip_coordinates g ON g.zip_prefix = a.plz_praefix
