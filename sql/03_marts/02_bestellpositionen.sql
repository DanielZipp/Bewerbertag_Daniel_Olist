-- 1 Zeile pro verkauftem Stück. Verbindet Bestellung, Kunde und Produkt, z.B. für "Wer hat Kategorie X gekauft?" oder Umsatz je Kategorie und Monat.
SELECT
    i.order_id                                                  AS bestellung_id,           -- Schlüssel zu marts.bestellungen
    i.order_item_id                                             AS position,                -- Laufende Nummer innerhalb der Bestellung
    i.product_id                                                AS produkt_id,              -- Schlüssel zu marts.produkte
    i.seller_id                                                 AS verkaeufer_id,           -- Verkäufer im Marktplatz
    b.kunden_id,                                                                            -- Person, Schlüssel zu marts.kunden

    -- Bestellung
    b.bestellzeitpunkt,                                                                     -- Zeitpunkt des Kaufs
    b.bestellmonat,                                                                         -- Erster Tag des Kaufmonats
    b.bestellstatus,                                                                        -- Status der Bestellung (deutsch)
    b.ist_gueltig,
    b.ist_zu_pruefen,                                                                       -- Bestellung hat unplausible Daten, siehe marts.bestellungen.pruefgruende                                                                          -- false bei storniert/nicht_verfuegbar
    b.ist_erstbestellung,                                                                   -- true = Erstkauf der Person
    b.ist_verspaetet,                                                                       -- Bestellung kam nach dem zugesagten Datum
    b.bewertung,                                                                            -- Sterne der Bestellung (1-5)
    b.bundesstaat                                               AS kunden_bundesstaat,      -- Bundesstaat der Lieferadresse

    -- Produkt
    p.category                                                  AS kategorie,               -- Produktkategorie (englisch)

    -- Werte
    i.price                                                     AS preis,                   -- Artikelpreis (R$)
    i.freight_value                                             AS fracht,                  -- Frachtanteil dieser Position (R$)
    i.price + i.freight_value                                   AS positionswert,           -- Preis + Fracht (R$), auch für ungültige Bestellungen
    CASE WHEN b.ist_gueltig THEN i.price + i.freight_value ELSE 0 END AS umsatz,           -- Preis + Fracht (R$), 0 bei ungültigen Bestellungen

    s.state                                                     AS verkaeufer_bundesstaat   -- Bundesstaat des Verkäufers

FROM staging.stg_order_items        i
JOIN marts.bestellungen             b ON b.bestellung_id = i.order_id
LEFT JOIN intermediate.int_products p USING (product_id)
LEFT JOIN staging.stg_sellers       s USING (seller_id)
