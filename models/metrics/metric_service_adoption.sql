-- Grain: 1 row. Share of transacting users who used 2+ different services (cross-service adoption).
with per_user as (
    select user_id, count(distinct service) as n_services
    from {{ ref('fct_transactions') }}
    where is_success
    group by 1
)

select
    count(*)                              as n_users_with_txn,
    count(*) filter (where n_services >= 2) as n_users_multi_service,
    round(avg((n_services >= 2)::int), 3) as share_multi_service
from per_user
