-- Grain: 1 row per funnel step (4 rows), counted per SESSION.
-- Events with a missing user_id still have a session_id, so they are kept for steps 1-3.
-- Step 4: a successful transaction by the same user and service within 120 s after the click.
-- (First attempts happen ~30 s after the click; retries happen later, so they are not counted here.)
with sessions as (
    select
        session_id,
        max(case when event_type = 'open_app'     then 1 else 0 end) as opened,
        max(case when event_type = 'view_service' then 1 else 0 end) as viewed,
        max(case when event_type = 'click_pay'    then 1 else 0 end) as clicked
    from {{ ref('fct_app_events') }}
    group by session_id
),

converted as (
    select count(distinct e.session_id) as n
    from {{ ref('fct_app_events') }} as e
    join {{ ref('fct_transactions') }} as t
        on  t.user_id = e.user_id
        and t.service = e.service
        and t.is_success
        and t.txn_time between e.event_time and e.event_time + interval 120 second
    where e.event_type = 'click_pay'
),

totals as (
    select
        sum(opened)  as open_app,
        sum(viewed)  as view_service,
        sum(clicked) as click_pay,
        (select n from converted) as successful_payment
    from sessions
),

steps as (
    select 1 as step_order, 'open_app'           as step, open_app           as sessions from totals
    union all
    select 2 as step_order, 'view_service'       as step, view_service       as sessions from totals
    union all
    select 3 as step_order, 'click_pay'          as step, click_pay          as sessions from totals
    union all
    select 4 as step_order, 'successful_payment' as step, successful_payment as sessions from totals
)

select
    step_order,
    step,
    cast(sessions as bigint) as sessions,
    round(sessions * 1.0 / lag(sessions) over (order by step_order), 3)         as rate_vs_previous_step,
    round(sessions * 1.0 / first_value(sessions) over (order by step_order), 3) as rate_vs_first_step
from steps
