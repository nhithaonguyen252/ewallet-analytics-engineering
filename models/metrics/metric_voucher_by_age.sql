-- Grain: 1 row per age group (successful transactions only).
-- Only REDEEMED vouchers are observable, so this cannot measure the causal effect of vouchers.
select
    u.age_group,
    count(*)                                   as n_success_txn,
    count(*) filter (where t.has_voucher)      as n_voucher_txn,
    round(avg(t.has_voucher::int), 3)          as voucher_share,
    cast(round(avg(t.amount) filter (where t.has_voucher), 0) as bigint)     as avg_amount_with_voucher_vnd,
    cast(round(avg(t.amount) filter (where not t.has_voucher), 0) as bigint) as avg_amount_without_voucher_vnd
from {{ ref('fct_transactions') }} as t
join {{ ref('dim_users') }} as u on t.user_id = u.user_id
where t.is_success
group by 1
