-- Fails if the voucher-intensity table does not add up to all redemptions.
select *
from (select sum(n_redemptions) as n from {{ ref('metric_voucher_intensity') }}) as m
where m.n != (select count(*) from {{ ref('stg_promo_redemptions') }})