-- Grain: 1 row (summary of the whole user base).
-- Time from signup to the first successful transaction.
-- Caveat: users who signed up in the last weeks have had little time, so share_never_transacted is slightly overstated.
with first_success as (
    select user_id, min(txn_time) as first_success_time
    from {{ ref('fct_transactions') }}
    where is_success
    group by 1
),

days as (
    select
        u.user_id,
        date_diff('day', u.signup_date, cast(f.first_success_time as date)) as days_to_first_txn
    from {{ ref('dim_users') }} as u
    left join first_success as f on u.user_id = f.user_id
)

select
    count(*)                                              as n_users,
    count(days_to_first_txn)                              as n_users_with_txn,
    round(1 - count(days_to_first_txn) * 1.0 / count(*), 3) as share_never_transacted,
    median(days_to_first_txn)                             as median_days,
    quantile_cont(days_to_first_txn, 0.9)                 as p90_days,
    round(avg((days_to_first_txn = 0)::int), 3)           as share_same_day,
    round(avg((days_to_first_txn <= 7)::int), 3)          as share_within_7_days
from days
