-- Grain: 1 row per transaction attempt (txn_id).
-- Cleaning: remove duplicated txn_id, standardise status casing, cast types.
with source as (

    select * from {{ source('raw', 'transactions') }}

),

deduplicated as (

    select
        *,
        row_number() over (partition by txn_id order by txn_time) as rn
    from source

)

select
    txn_id,
    user_id,
    merchant_id,
    service,
    cast(amount as bigint)      as amount,
    lower(trim(status))         as status,
    cast(txn_time as timestamp) as txn_time
from deduplicated
where rn = 1
