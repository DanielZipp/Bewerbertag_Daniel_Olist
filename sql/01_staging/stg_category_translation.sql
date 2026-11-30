-- Kategorie-Übersetzung PT -> EN. Zwei Kategorien fehlen in der Quelle und 'unknown' kommt aus stg_products, daher manuell ergänzt.
SELECT
    trim(product_category_name)         AS category_name,
    trim(product_category_name_english) AS category_name_en
FROM raw.category_translation

UNION ALL

SELECT * FROM (VALUES
    ('pc_gamer', 'pc_gamer'),
    ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_and_food_preparers'),
    ('unknown', 'unknown')
) AS missing(category_name, category_name_en)
