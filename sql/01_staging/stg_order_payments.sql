-- Zahlungen. Eine Bestellung kann mehrere Zahlungen haben (payment_sequential), z.B. Kreditkarte + Gutschein.
SELECT
    trim(order_id)                          AS order_id,
    CAST(payment_sequential AS INTEGER)     AS payment_sequential,
    lower(trim(payment_type))               AS payment_type,
    CAST(payment_installments AS INTEGER)   AS installments,
    CAST(payment_value AS DECIMAL(12, 2))   AS payment_value
FROM raw.order_payments
