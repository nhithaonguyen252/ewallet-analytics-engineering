-- Logic check: each funnel step can only keep or lose sessions compared with the previous one.
select step, sessions, rate_vs_previous_step
from {{ ref('metric_funnel') }}
where rate_vs_previous_step > 1
