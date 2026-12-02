-- Logic check: any transaction (B) can never be fewer users than successful transactions (A).
select activity_month, mau_successful_txn, mau_any_txn
from {{ ref('metric_mau_by_definition') }}
where mau_any_txn < mau_successful_txn
