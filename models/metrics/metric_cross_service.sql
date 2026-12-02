-- Grain: 1 row per group (1 service vs 2+ services in the signup month).
-- Compares month-1 retention. This is a CORRELATION, not proof that using more services causes retention.
with first_month as (
    select a.user_id, a.n_services, u.signup_month
    from {{ ref('fct_user_monthly_activity') }} as a
    join {{ ref('dim_users') }} as u
        on a.user_id = u.user_id and a.active_month = u.signup_month
    where u.signup_month < (select max(txn_month) from {{ ref('fct_transactions') }})
)

select
    case when f.n_services >= 2 then '2+ services' else '1 service' end as service_group,
    count(*)                                          as n_users,
    round(avg((a1.user_id is not null)::int), 3)      as month_1_retention
from first_month as f
left join {{ ref('fct_user_monthly_activity') }} as a1
    on  a1.user_id = f.user_id
    and date_diff('month', f.signup_month, a1.active_month) = 1
group by 1
