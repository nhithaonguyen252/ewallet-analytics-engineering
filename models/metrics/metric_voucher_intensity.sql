-- Grain: 1 row per bucket of "vouchers redeemed per user".
-- Shows how concentrated voucher usage is. Redemptions also grow with how often a user transacts,
-- so this is a monitoring signal, not proof of abuse.
with per_user as (
    select user_id, count(*) as n_redemptions
    from {{ ref('fct_transactions') }}
    where has_voucher and user_id is not null
    group by 1
),

bucketed as (
    select
        user_id,
        n_redemptions,
        case
            when n_redemptions = 1  then 1
            when n_redemptions = 2  then 2
            when n_redemptions = 3  then 3
            when n_redemptions <= 5 then 4
            when n_redemptions <= 10 then 5
            else 6
        end as bucket_order
    from per_user
)

select
    bucket_order,
    case bucket_order
        when 1 then '1'
        when 2 then '2'
        when 3 then '3'
        when 4 then '4-5'
        when 5 then '6-10'
        else '11+'
    end as bucket,
    count(*)                                                        as n_users,
    sum(n_redemptions)                                              as n_redemptions,
    round(count(*) * 1.0 / sum(count(*)) over (), 3)                as share_of_users,
    round(sum(n_redemptions) * 1.0 / sum(sum(n_redemptions)) over (), 3) as share_of_redemptions
from bucketed
group by 1, 2