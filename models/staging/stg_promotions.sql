-- Grain: 1 row per voucher campaign.
select
    voucher_id,
    voucher_type,
    value,
    cast(start_date as date) as start_date,
    cast(end_date as date)   as end_date
from {{ source('raw', 'promotions') }}
