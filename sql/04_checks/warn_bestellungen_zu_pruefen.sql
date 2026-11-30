-- severity: warn
-- Bestellungen mit unplausiblen Daten (Anzahl je Regel). Sie bleiben drin und sind über ist_zu_pruefen / pruefgruende filterbar.
SELECT grund, count(*) AS anzahl
FROM (
    SELECT unnest(string_split(pruefgruende, ', ')) AS grund
    FROM marts.bestellungen
    WHERE ist_zu_pruefen
)
GROUP BY grund
ORDER BY anzahl DESC
