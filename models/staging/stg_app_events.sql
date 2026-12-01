-- Grain: 1 row per app event (event_id).
-- Known issue: ~1% of events have a NULL user_id. We KEEP them (they still have a
-- session_id, so they are valid for session-level funnels) and flag them instead.
select
    event_id,
    user_id,
    session_id,
    event_type,
    service,
    cast(event_time as timestamp) as event_time,
    user_id is null               as is_user_missing
from {{ source('raw', 'app_events') }}
