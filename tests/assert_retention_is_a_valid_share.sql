-- Logic check: retention is a share in [0, 1] and active users cannot exceed eligible users.
select group_type, group_value, months_since_signup, n_eligible, n_active, retention
from {{ ref('metric_retention') }}
where retention < 0 or retention > 1 or n_active > n_eligible
