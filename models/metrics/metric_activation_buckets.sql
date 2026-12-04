-- Grain: 1 row per time-to-first-transaction bucket.
-- Shares are computed over ALL users, so "never transacted" is its own bucket.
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
),

bucketed as (
    select
        case
            when days_to_first_txn is null then 6
            when days_to_first_txn = 0     then 1
            when days_to_first_txn <= 3    then 2
            when days_to_first_txn <= 7    then 3
            when days_to_first_txn <= 30   then 4
            else 5
        end as bucket_order
    from days
)

select
    bucket_order,
    case bucket_order
        when 1 then 'Same day'
        when 2 then '1-3 days'
        when 3 then '4-7 days'
        when 4 then '8-30 days'
        when 5 then '31+ days'
        else 'Never transacted'
    end as bucket,
    count(*)                                  as n_users,
    round(count(*) * 1.0 / sum(count(*)) over (), 3) as share_of_users
from bucketed
group by 1, 2