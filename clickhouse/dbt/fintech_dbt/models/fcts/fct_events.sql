{{ config(
    materialized='table',
    engine='MergeTree()',
    order_by='event_id',
    tags=['scheduled'],
    meta={
        'schedule_unit': 'hour',
        'schedule_every': 1
    }
) }}

SELECT
    e.event_id,
    e.customer_id,
    e.product_id,
    e.device_os,
    e.search_query,
    e.event_type,
    e.event_datetime

FROM {{ ref('stg_events') }} e
