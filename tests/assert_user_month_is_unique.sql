-- Grain check: one row per user per month.
select user_id, active_month, count(*) as n
from {{ ref('fct_user_monthly_activity') }}
group by 1, 2
having count(*) > 1
