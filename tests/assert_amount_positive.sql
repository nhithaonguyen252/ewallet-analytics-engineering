-- Business rule: transaction amount must be greater than zero.
select txn_id, amount
from {{ ref('fct_transactions') }}
where amount <= 0
