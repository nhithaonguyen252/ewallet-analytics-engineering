-- Business rule: a user cannot transact before registering. Returns offending rows (must be empty).
select t.txn_id, t.user_id, t.txn_time, u.signup_date
from {{ ref('fct_transactions') }} as t
join {{ ref('dim_users') }} as u on t.user_id = u.user_id
where t.txn_date < u.signup_date
