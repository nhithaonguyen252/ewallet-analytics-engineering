-- Grain: 1 row per user x month with at least one SUCCESSFUL transaction.
-- Reused by MAU, retention and cross-service metrics so they all share one definition of "active".
select
    user_id,
    txn_month                   as active_month,
    count(*)                    as n_success_txn,
    sum(amount)                 as gmv,
    count(distinct service)     as n_services
from {{ ref('fct_transactions') }}
where is_success
group by 1, 2
