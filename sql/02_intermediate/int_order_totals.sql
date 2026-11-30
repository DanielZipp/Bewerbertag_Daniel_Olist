-- Warenkorb je Bestellung: Summe über alle Positionen (jede Position = 1 Stück).
SELECT
    order_id,
    count(*)                        AS items_count,
    count(DISTINCT product_id)      AS distinct_products,
    sum(price)                      AS goods_value,
    sum(freight_value)              AS freight_value,
    sum(price + freight_value)      AS order_value
FROM staging.stg_order_items
GROUP BY order_id
