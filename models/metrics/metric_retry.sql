-- Grain: 1 row. What happens after an ORIGINAL failed payment?
-- A retry = next transaction of the same user and service within 10 minutes.
-- Failed attempts that are themselves retries are excluded so we only study original failures.
with seq as (
    select
        user_id, service, txn_time, status,
        lag(status)    over w as prev_status,
        lag(txn_time)  over w as prev_time,
        lead(status)   over w as next_status,
        lead(txn_time) over w as next_time
    from {{ ref('fct_transactions') }}
    window w as (partition by user_id, service order by txn_time)
),

original_failures as (
    select *
    from seq
    where status = 'failed'
      and not coalesce(prev_status = 'failed' and txn_time - prev_time <= interval 10 minute, false)
)

select
    count(*) as n_original_failures,
    round(avg((next_time is not null and next_time - txn_time <= interval 10 minute)::int), 3) as share_retried,
    round(avg((next_status = 'success')::int)
          filter (where next_time - txn_time <= interval 10 minute), 3)                         as retry_success_rate
from original_failures
