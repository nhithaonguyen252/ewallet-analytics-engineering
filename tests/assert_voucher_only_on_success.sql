-- Business rule: a voucher can only be redeemed on a successful transaction.
select txn_id, status, voucher_id
from {{ ref('fct_transactions') }}
where has_voucher and not is_success
