{{ config(
    materialized='table',
    engine='MergeTree()',
    order_by='payment_id',
    tags=['scheduled'],
    meta={
        'schedule_unit': 'hour',
        'schedule_every': 1
    }
) }}

SELECT
    p.payment_id,
    p.order_id,
    p.payment_datetime,
    p.method,
    p.status,
    p.amount,
    p.is_successful_payment

FROM {{ ref('stg_payments') }} p
