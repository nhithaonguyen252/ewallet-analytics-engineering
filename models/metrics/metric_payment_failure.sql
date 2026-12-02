-- Grain: 1 row per service x hour of day (all transaction attempts, retries included).
-- Aggregate to peak/off-peak in the BI layer to avoid averaging averages.
select
    service,
    txn_hour,
    count(*)                                  as n_attempts,
    count(*) filter (where not is_success)    as n_failed,
    round(avg((not is_success)::int), 3)      as fail_rate
from {{ ref('fct_transactions') }}
group by 1, 2
