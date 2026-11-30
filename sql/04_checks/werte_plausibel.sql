-- Wertebereiche: keine negativen Beträge, Bewertungen 1-5, Lieferung nicht vor dem Kauf.
SELECT 'negativer Betrag' AS problem, bestellung_id FROM marts.bestellungen WHERE warenwert < 0 OR fracht < 0
UNION ALL
SELECT 'Bewertung außerhalb 1-5', bestellung_id FROM marts.bestellungen WHERE bewertung NOT BETWEEN 1 AND 5
UNION ALL
SELECT 'Zustellung vor Kauf', bestellung_id FROM marts.bestellungen WHERE lieferdauer_tage < 0
