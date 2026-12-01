-- Grain: 1 row per merchant.
-- Cleaning: standardise category spelling (e.g. 'f&b' -> 'F&B').
select
    merchant_id,
    merchant_name,
    case lower(trim(category))
        when 'f&b'           then 'F&B'
        when 'retail'        then 'Retail'
        when 'telco'         then 'Telco'
        when 'utility'       then 'Utility'
        when 'entertainment' then 'Entertainment'
        when 'transport'     then 'Transport'
        else category
    end as category
from {{ source('raw', 'merchants') }}
