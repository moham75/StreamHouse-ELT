select f.order_id
from {{ ref('fct_orders') }} f
inner join {{ ref('stg_orders') }} o on f.order_id = o.order_id
where f.order_net_amount != round(f.order_gross_amount - f.order_gross_amount * o.discount_rate, 2)
   or (f.order_net_amount = 0 and f.refund_ratio != 0)
