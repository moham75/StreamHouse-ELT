{{ config(
    materialized='table',
    engine='MergeTree()',
    order_by='order_id',
    tags=['scheduled'],
    meta={
        'schedule_unit': 'hour',
        'schedule_every': 1
    }
) }}

WITH order_totals AS (

    SELECT
        order_id,
        SUM(line_amount) AS order_gross_amount
    FROM {{ ref('stg_order_items') }}
    GROUP BY order_id

),

refunds AS (

    SELECT
        order_id,
        SUM(amount) AS refund_amount
    FROM {{ ref('stg_refunds') }}
    GROUP BY order_id

),

payments AS (

    SELECT
        order_id,
        argMax(status, (payment_ts, payment_id)) AS status,
        max(is_successful_payment) AS is_successful_payment
    FROM {{ ref('stg_payments') }}
    GROUP BY order_id

)

SELECT
    o.order_id AS order_id,
    o.customer_id,
    o.merchant_id,
    o.order_datetime,
    ot.order_gross_amount AS order_gross_amount,
    round(ot.order_gross_amount * (1 - o.discount_rate), 2) AS order_net_amount,
    p.status AS status,
    p.is_successful_payment AS is_successful_payment,
    coalesce(r.refund_amount, 0) AS refund_amount,
    if(order_net_amount > 0, toFloat64(refund_amount) / nullIf(toFloat64(order_net_amount), 0), 0) AS refund_ratio

FROM {{ ref('stg_orders') }} o
LEFT JOIN order_totals ot
    ON o.order_id = ot.order_id
LEFT JOIN payments p
    ON o.order_id = p.order_id
LEFT JOIN refunds r
    ON o.order_id = r.order_id
