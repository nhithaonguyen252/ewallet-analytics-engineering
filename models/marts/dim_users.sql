-- Grain: 1 row per user.
select
    user_id,
    signup_date,
    cast(date_trunc('month', signup_date) as date) as signup_month,
    province,
    age_group,
    signup_channel
from {{ ref('stg_users') }}
