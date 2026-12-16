select payment_id
from {{ ref('fct_payments') }}
where is_successful_payment != (coalesce(status, '') = 'captured')
