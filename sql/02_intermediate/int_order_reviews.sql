-- Bewertung je Bestellung. Bei mehreren Bewertungen zählt die zuletzt beantwortete (aktuellste Meinung).
SELECT
    order_id,
    arg_max(review_score, review_answered_ts)               AS review_score,
    arg_max(comment_message IS NOT NULL, review_answered_ts) AS has_comment,
    count(*)                                                AS reviews_count
FROM staging.stg_order_reviews
GROUP BY order_id
