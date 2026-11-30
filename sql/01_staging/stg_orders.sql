-- Bestellungen typisiert. customer_id gilt nur für diese eine Bestellung, die Person steckt in stg_customers.customer_unique_id.
-- Fehlende Zeitstempel sind fachlich erwartbar (z.B. noch nicht zugestellt) und bleiben NULL.
SELECT
    trim(order_id)                                      AS order_id,
    trim(customer_id)                                   AS customer_id,
    lower(trim(order_status))                           AS order_status,
    CAST(order_purchase_timestamp AS TIMESTAMP)         AS purchase_ts,
    CAST(order_approved_at AS TIMESTAMP)                AS approved_ts,
    CAST(order_delivered_carrier_date AS TIMESTAMP)     AS delivered_carrier_ts,
    CAST(order_delivered_customer_date AS TIMESTAMP)    AS delivered_customer_ts,
    CAST(order_estimated_delivery_date AS TIMESTAMP)    AS estimated_delivery_ts
FROM raw.orders
