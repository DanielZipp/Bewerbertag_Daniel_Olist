-- Top-10-% und Top-20-% umfassen ungefähr 10 % bzw. 20 % der Käufer (Gleichstände erlauben eine kleine Abweichung).
WITH anteile AS (
    SELECT
        avg(ist_top_10_prozent::INT) * 100 AS top_10,
        avg(ist_top_20_prozent::INT) * 100 AS top_20
    FROM marts.kunden
    WHERE hat_gekauft
)
SELECT * FROM anteile
WHERE top_10 NOT BETWEEN 9.5 AND 10.5
   OR top_20 NOT BETWEEN 19.5 AND 20.5
