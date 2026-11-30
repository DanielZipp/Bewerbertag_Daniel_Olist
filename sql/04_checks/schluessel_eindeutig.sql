-- Primärschlüssel aller Ziel-Tabellen sind eindeutig.
SELECT 'bestellungen' AS tabelle, bestellung_id AS schluessel FROM marts.bestellungen GROUP BY ALL HAVING count(*) > 1
UNION ALL
SELECT 'bestellpositionen', bestellung_id || '-' || position FROM marts.bestellpositionen GROUP BY ALL HAVING count(*) > 1
UNION ALL
SELECT 'produkte', produkt_id FROM marts.produkte GROUP BY ALL HAVING count(*) > 1
UNION ALL
SELECT 'kategorien', kategorie FROM marts.kategorien GROUP BY ALL HAVING count(*) > 1
UNION ALL
SELECT 'kunden', kunden_id FROM marts.kunden GROUP BY ALL HAVING count(*) > 1
