-- Grain: 1 row per transaction ATTEMPT (failed attempts and retries included).
-- The voucher join must not multiply rows: stg_promo_redemptions is unique per txn_id.
select
    t.txn_id,
    t.user_id,
    t.merchant_id,
    t.service,
    t.amount,
    t.status,
    t.status = 'success'                            as is_success,
    t.txn_time,
    cast(t.txn_time as date)                        as txn_date,
    cast(date_trunc('month', t.txn_time) as date)   as txn_month,
    extract(hour from t.txn_time)                   as txn_hour,
    r.voucher_id is not null                        as has_voucher,
    r.voucher_id
from {{ ref('stg_transactions') }} as t
left join {{ ref('stg_promo_redemptions') }} as r
    on t.txn_id = r.txn_id
