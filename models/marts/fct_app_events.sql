-- Grain: 1 row per app event.
select
    *,
    cast(event_time as date)                        as event_date,
    cast(date_trunc('month', event_time) as date)   as event_month
from {{ ref('stg_app_events') }}
