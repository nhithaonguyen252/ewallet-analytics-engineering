-- Grain: 1 row per calendar month.
-- Shows how MAU changes with the definition of "active user".
--   A (proposed standard): at least one SUCCESSFUL transaction in the month
--   B: at least one transaction of any status
--   C: opened the app (events with a known user_id only)
with a as (
    select txn_month as activity_month, count(distinct user_id) as mau_successful_txn
    from {{ ref('fct_transactions') }}
    where is_success
    group by 1
),

b as (
    select txn_month as activity_month, count(distinct user_id) as mau_any_txn
    from {{ ref('fct_transactions') }}
    group by 1
),

c as (
    select event_month as activity_month, count(distinct user_id) as mau_app_open
    from {{ ref('fct_app_events') }}
    where event_type = 'open_app' and not is_user_missing
    group by 1
)

select
    a.activity_month,
    a.mau_successful_txn,
    b.mau_any_txn,
    c.mau_app_open,
    round(100.0 * (c.mau_app_open - a.mau_successful_txn) / a.mau_successful_txn, 1) as app_open_uplift_pct
from a
join b on a.activity_month = b.activity_month
join c on a.activity_month = c.activity_month
