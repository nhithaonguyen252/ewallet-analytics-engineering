-- Grain: 1 row per merchant.
select
    merchant_id,
    merchant_name,
    category
from {{ ref('stg_merchants') }}
