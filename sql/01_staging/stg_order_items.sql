-- Bestellpositionen. Jede Zeile = genau 1 Stück, order_item_id ist die laufende Positionsnummer (keine Menge).
SELECT
    trim(order_id)                          AS order_id,
    CAST(order_item_id AS INTEGER)          AS order_item_id,
    trim(product_id)                        AS product_id,
    trim(seller_id)                         AS seller_id,
    CAST(shipping_limit_date AS TIMESTAMP)  AS shipping_limit_ts,
    CAST(price AS DECIMAL(12, 2))           AS price,
    CAST(freight_value AS DECIMAL(12, 2))   AS freight_value
FROM raw.order_items
