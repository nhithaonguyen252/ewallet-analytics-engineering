-- Grain: 1 row per calendar month (successful transactions only).
-- txn_per_active_user removes the effect of user growth so seasonality becomes visible.
with monthly as (
    select
        txn_month,
        count(*)                     as n_success_txn,
        count(distinct user_id)      as mau,
        cast(sum(amount) as bigint)  as gmv_vnd
    from {{ ref('fct_transactions') }}
    where is_success
    group by 1
)

select
    txn_month,
    n_success_txn,
    mau,
    round(n_success_txn * 1.0 / mau, 2)                              as txn_per_active_user,
    gmv_vnd,
    cast(round(gmv_vnd * 1.0 / n_success_txn, 0) as bigint)          as avg_ticket_vnd,
    lag(gmv_vnd, 12) over (order by txn_month)                       as gmv_same_month_last_year_vnd,
    round(100.0 * (gmv_vnd * 1.0 / lag(gmv_vnd, 12) over (order by txn_month) - 1), 1) as gmv_yoy_pct
from monthly
