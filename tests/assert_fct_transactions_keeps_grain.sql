-- Grain check: joining vouchers must not add or drop rows versus staging.
select 1 as grain_mismatch
where (select count(*) from {{ ref('stg_transactions') }})
   != (select count(*) from {{ ref('fct_transactions') }})
