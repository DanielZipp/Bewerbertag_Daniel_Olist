-- Felder, nach denen gefiltert wird, sind nie leer.
SELECT 'bestellungen.kunden_id' AS feld, bestellung_id AS schluessel FROM marts.bestellungen WHERE kunden_id IS NULL
UNION ALL
SELECT 'bestellungen.bestellzeitpunkt', bestellung_id FROM marts.bestellungen WHERE bestellzeitpunkt IS NULL
UNION ALL
SELECT 'produkte.kategorie', produkt_id FROM marts.produkte WHERE kategorie IS NULL
UNION ALL
SELECT 'kunden.bundesstaat', kunden_id FROM marts.kunden WHERE bundesstaat IS NULL
UNION ALL
SELECT 'kunden.umsatz_segment', kunden_id FROM marts.kunden WHERE umsatz_segment IS NULL
