-- Grain: 1 row per redeemed transaction (txn_id): a transaction can use at most one voucher.
with source as (

    select * from {{ source('raw', 'promo_redemptions') }}

),

deduplicated as (

    select
        *,
        row_number() over (partition by txn_id order by redemption_id) as rn
    from source

)

select
    redemption_id,
    user_id,
    voucher_id,
    txn_id
from deduplicated
where rn = 1
