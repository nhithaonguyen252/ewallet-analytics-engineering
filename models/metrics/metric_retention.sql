-- Grain: 1 row per (group_type, group_value, months_since_signup).
-- group_type = 'channel'      -> group_value is the signup channel
-- group_type = 'cohort_month' -> group_value is the signup month
-- Retention at month k = share of the group with >= 1 successful transaction k months after the signup month.
-- IMPORTANT: the denominator (n_eligible) only counts users who have had enough time to be observed
-- for k months. Dividing by all users would understate retention (right-censoring bias).
{% set max_k = 12 %}
{% set groupings = [('signup_channel', 'channel'), ('signup_month', 'cohort_month')] %}

with last_month as (
    select max(txn_month) as m from {{ ref('fct_transactions') }}
)

{% for col, label in groupings %}
,
eligible_{{ label }} as (
    select
        cast(u.{{ col }} as varchar) as group_value,
        r.k,
        count(*) as n_eligible
    from {{ ref('dim_users') }} as u
    cross join last_month
    join range(0, {{ max_k + 1 }}) as r(k)
        on r.k <= date_diff('month', u.signup_month, last_month.m)
    group by 1, 2
),

active_{{ label }} as (
    select
        cast(u.{{ col }} as varchar) as group_value,
        date_diff('month', u.signup_month, a.active_month) as k,
        count(*) as n_active
    from {{ ref('fct_user_monthly_activity') }} as a
    join {{ ref('dim_users') }} as u on a.user_id = u.user_id
    group by 1, 2
)
{% endfor %}

{% for col, label in groupings %}
select
    '{{ label }}'                                  as group_type,
    e.group_value,
    e.k                                            as months_since_signup,
    e.n_eligible,
    coalesce(a.n_active, 0)                        as n_active,
    round(coalesce(a.n_active, 0) * 1.0 / e.n_eligible, 3) as retention
from eligible_{{ label }} as e
left join active_{{ label }} as a
    on e.group_value = a.group_value and e.k = a.k
{% if not loop.last %}union all{% endif %}
{% endfor %}
