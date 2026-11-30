-- Produkte mit englischem Kategorienamen.
SELECT
    p.product_id,
    coalesce(t.category_name_en, p.category_name)   AS category,
    p.category_name                                 AS category_pt,
    p.weight_g,
    p.length_cm,
    p.height_cm,
    p.width_cm,
    p.photos_qty
FROM staging.stg_products                   p
LEFT JOIN staging.stg_category_translation  t USING (category_name)
