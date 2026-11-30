-- Produkte. Tippfehler der Quelle ("lenght") korrigiert, Produkte ohne Kategorie -> 'unknown'.
SELECT
    trim(product_id)                                    AS product_id,
    coalesce(nullif(trim(product_category_name), ''), 'unknown') AS category_name,
    CAST(product_name_lenght AS INTEGER)                AS name_length,
    CAST(product_description_lenght AS INTEGER)         AS description_length,
    CAST(product_photos_qty AS INTEGER)                 AS photos_qty,
    CAST(product_weight_g AS INTEGER)                   AS weight_g,
    CAST(product_length_cm AS INTEGER)                  AS length_cm,
    CAST(product_height_cm AS INTEGER)                  AS height_cm,
    CAST(product_width_cm AS INTEGER)                   AS width_cm
FROM raw.products
