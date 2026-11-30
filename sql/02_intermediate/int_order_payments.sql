-- Zahlungen je Bestellung. Hauptzahlungsart = Zahlungsart mit dem höchsten Betrag, ins Deutsche übersetzt.
SELECT
    order_id,
    CASE arg_max(payment_type, payment_value)
        WHEN 'credit_card' THEN 'Kreditkarte'
        WHEN 'debit_card'  THEN 'Debitkarte'
        WHEN 'boleto'      THEN 'Boleto'
        WHEN 'voucher'     THEN 'Gutschein'
        ELSE 'Unbekannt'
    END                                         AS main_payment_type,
    count(*)                                    AS payments_count,
    bool_or(payment_type = 'voucher')           AS used_voucher,
    max(installments)                           AS max_installments,
    sum(payment_value)                          AS total_paid
FROM staging.stg_order_payments
GROUP BY order_id
