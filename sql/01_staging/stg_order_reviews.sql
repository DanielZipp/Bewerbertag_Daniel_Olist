-- Bewertungen. review_id ist nicht eindeutig und manche Bestellungen haben mehrere Bewertungen,
-- eindeutig ist erst (review_id, order_id). Leere Kommentare -> NULL.
SELECT
    trim(review_id)                             AS review_id,
    trim(order_id)                              AS order_id,
    CAST(review_score AS INTEGER)               AS review_score,
    nullif(trim(review_comment_title), '')      AS comment_title,
    nullif(trim(review_comment_message), '')    AS comment_message,
    CAST(review_creation_date AS TIMESTAMP)     AS review_created_ts,
    CAST(review_answer_timestamp AS TIMESTAMP)  AS review_answered_ts
FROM raw.order_reviews
