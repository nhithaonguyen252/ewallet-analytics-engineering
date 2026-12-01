"""
Sinh dữ liệu GIẢ LẬP kiểu ví điện tử (e-wallet) để làm project Analytics Engineering.
Chạy được trên Google Colab hoặc máy local.

Cách chạy trên Colab:
    !pip install faker pandas numpy
    %run generate_wallet_data.py      (hoặc dán cả file vào một cell rồi chạy)

Kết quả: thư mục raw_data/ gồm 6 file CSV:
    users, merchants, transactions, app_events, promotions, promo_redemptions

LƯU Ý: đây là dữ liệu giả lập, không phải dữ liệu thật của MoMo hay ví nào.

QUY LUẬT ĐÃ CÀI SẴN (để phân tích có cái để tìm):
  1. Retention theo kênh đăng ký: referral > organic > partner > ads
  2. User dùng từ 2 dịch vụ trở lên quay lại nhiều hơn
  3. Giao dịch 'movie' fail nhiều hơn vào giờ cao điểm 19h-21h
  4. Giao dịch fail có ~60% được user thử lại (retry), retry thành công ~85%
  5. Phiên có voucher (nhất là nhóm 18-24) có conversion funnel cao hơn
  6. Funnel: open_app -> view_service -> click_pay -> tạo giao dịch
  7. MÙA VỤ: số phiên dùng app tăng vào tháng 11 (11/11), tháng 12 (12/12 + cuối năm),
     tháng 1 và tháng 2 (mùa Tết). Hệ số xem biến SEASON bên dưới.

LỖI DỮ LIỆU CỐ Ý (để viết staging + tests):
  - ~0.5% dòng giao dịch bị ghi trùng (trùng txn_id)
  - ~1% app_events có user_id null
  - ~2% status viết hoa/thường lẫn lộn (SUCCESS, Success, success)
  - ~5% merchants.category viết không đồng nhất (F&B, f&b, ...)
"""
import os
import numpy as np
import pandas as pd

try:
    from faker import Faker
    fake = Faker("vi_VN")
    Faker.seed(42)
except ImportError:  # không có faker thì vẫn chạy được
    fake = None

SEED = 42
rng = np.random.default_rng(SEED)

OUT_DIR = "raw_data"
N_USERS = 20_000
N_MONTHS = 24                       # 11/2024 -> 10/2026 (2 năm)
START = pd.Timestamp("2024-11-01")
N_MERCHANTS = 500
N_PROMOS = 20

os.makedirs(OUT_DIR, exist_ok=True)

SERVICES = ["qr_payment", "transfer", "topup", "bill", "movie", "bus"]
SERVICE_W = [0.35, 0.25, 0.15, 0.10, 0.10, 0.05]
SERVICE_CATEGORY = {            # dịch vụ -> ngành merchant
    "qr_payment": ["F&B", "Retail"],
    "topup": ["Telco"],
    "bill": ["Utility"],
    "movie": ["Entertainment"],
    "bus": ["Transport"],
    "transfer": [],             # chuyển tiền: không có merchant
}
AMOUNT_MEDIAN = {               # VND
    "qr_payment": 80_000, "transfer": 500_000, "topup": 100_000,
    "bill": 400_000, "movie": 180_000, "bus": 15_000,
}
CHANNELS = ["organic", "referral", "ads", "partner"]
CHANNEL_W = [0.35, 0.20, 0.30, 0.15]
CHANNEL_RETENTION = {"referral": 0.80, "organic": 0.72, "partner": 0.62, "ads": 0.50}
PROVINCES = ["Ho Chi Minh", "Ha Noi", "Da Nang", "Can Tho", "Hai Phong",
             "Dong Nai", "Binh Duong", "Khanh Hoa", "Other"]
PROVINCE_W = [0.30, 0.22, 0.07, 0.04, 0.04, 0.06, 0.06, 0.03, 0.18]
AGE_GROUPS = ["18-24", "25-34", "35-44", "45+"]
AGE_W = [0.30, 0.38, 0.20, 0.12]

# Giờ trong ngày: cao điểm 11-13h và 19-21h
hour_w = np.ones(24)
hour_w[0:6] = 0.1
hour_w[11:14] = 3.0
hour_w[19:22] = 3.5
hour_w = hour_w / hour_w.sum()

# Hệ số mùa vụ theo THÁNG DƯƠNG LỊCH (nhân vào số phiên dùng app)
SEASON = {1: 1.15, 2: 1.20, 3: 1.00, 4: 1.00, 5: 1.00, 6: 1.00,
          7: 1.00, 8: 1.00, 9: 1.00, 10: 1.00, 11: 1.20, 12: 1.30}

month_starts = pd.Series([START + pd.DateOffset(months=i) for i in range(N_MONTHS)])


# ---------------------------------------------------------------- users
growth_w = np.linspace(1, 2, N_MONTHS)
growth_w = growth_w / growth_w.sum()
signup_m = rng.choice(N_MONTHS, N_USERS, p=growth_w)
signup_day = rng.integers(0, 28, N_USERS)

fav1_idx = rng.integers(0, len(SERVICES), N_USERS)
fav1_idx = rng.choice(len(SERVICES), N_USERS, p=SERVICE_W)
fav2_idx = (fav1_idx + rng.integers(1, len(SERVICES), N_USERS)) % len(SERVICES)
is_multi = rng.random(N_USERS) < 0.45

users = pd.DataFrame({
    "user_id": [f"U{i:06d}" for i in range(1, N_USERS + 1)],
    "signup_date": (month_starts[signup_m].values
                    + pd.to_timedelta(signup_day, unit="D")),
    "province": rng.choice(PROVINCES, N_USERS, p=PROVINCE_W),
    "age_group": rng.choice(AGE_GROUPS, N_USERS, p=AGE_W),
    "signup_channel": rng.choice(CHANNELS, N_USERS, p=CHANNEL_W),
})
# cột phụ để mô phỏng hành vi (KHÔNG xuất ra file)
sim = users[["user_id", "age_group", "signup_channel"]].copy()
sim["signup_m"] = signup_m
sim["signup_day"] = signup_day
sim["is_multi"] = is_multi
sim["fav1"] = np.array(SERVICES)[fav1_idx]
sim["fav2"] = np.array(SERVICES)[fav2_idx]


# ------------------------------------------------------------ merchants
merchant_rows = []
cats = ["F&B", "Retail", "Telco", "Utility", "Entertainment", "Transport"]
cat_w = [0.40, 0.25, 0.05, 0.08, 0.12, 0.10]
for i in range(1, N_MERCHANTS + 1):
    cat = rng.choice(cats, p=cat_w)
    name = fake.company() if fake else f"Merchant {i}"
    merchant_rows.append((f"M{i:04d}", name, cat))
merchants = pd.DataFrame(merchant_rows, columns=["merchant_id", "merchant_name", "category"])
merchants_clean = merchants.copy()  # bản sạch dùng để mô phỏng


# ------------------------------------------------------------ promotions
promotions = pd.DataFrame({
    "voucher_id": [f"V{i:03d}" for i in range(1, N_PROMOS + 1)],
    "voucher_type": rng.choice(["cashback", "discount_pct", "fixed_amount"], N_PROMOS),
    "value": rng.choice([5, 10, 15, 20, 10_000, 20_000, 30_000], N_PROMOS),
    "start_date": month_starts[rng.integers(0, N_MONTHS - 1, N_PROMOS)].values,
})
promotions["end_date"] = promotions["start_date"] + pd.to_timedelta(30, unit="D")


# ------------------------------------------- user-month: ai còn active?
months_df = pd.DataFrame({"m": range(N_MONTHS)})
um = sim.merge(months_df, how="cross")
um = um[um["m"] >= um["signup_m"]].copy()
um["k"] = um["m"] - um["signup_m"]            # số tháng kể từ khi đăng ký

base = um["signup_channel"].map(CHANNEL_RETENTION).values
multi_boost = np.where(um["is_multi"].values, 1.25, 1.0)
p_active = np.where(um["k"].values == 0, 0.95,
                    base * (0.88 ** (um["k"].values - 1)) * multi_boost)
p_active = np.clip(p_active, 0, 0.97)
um = um[rng.random(len(um)) < p_active].copy()


# ----------------------------------------------------------- sessions
season_by_m = np.array([SEASON[ms.month] for ms in month_starts])
lam = 3.0 * np.where(um["is_multi"].values, 1.4, 1.0) * season_by_m[um["m"].values]
n_sessions = 1 + rng.poisson(lam)
s = um.loc[um.index.repeat(n_sessions)].reset_index(drop=True)
n = len(s)

# thời điểm phiên (tháng đầu: không sớm hơn ngày đăng ký)
rand_day = rng.integers(0, 28, n)
first_month_day = s["signup_day"].values + (rng.random(n) * (28 - s["signup_day"].values)).astype(int)
day = np.where(s["k"].values == 0, first_month_day, rand_day)
hour = rng.choice(24, n, p=hour_w)
s["hour"] = hour
s["session_ts"] = (month_starts[s["m"]].values
                   + pd.to_timedelta(day, unit="D")
                   + pd.to_timedelta(hour, unit="h")
                   + pd.to_timedelta(rng.integers(0, 60, n), unit="m")
                   + pd.to_timedelta(rng.integers(0, 60, n), unit="s"))
s["session_id"] = np.arange(1, n + 1)

# dịch vụ của phiên
use_fav2 = s["is_multi"].values & (rng.random(n) < 0.40)
s["service"] = np.where(use_fav2, s["fav2"], s["fav1"])

# voucher + funnel
promo_prob = np.where(s["age_group"].values == "18-24", 0.30, 0.12)
s["is_promo"] = rng.random(n) < promo_prob
s["view"] = rng.random(n) < 0.75
s["click"] = s["view"] & (rng.random(n) < np.where(s["is_promo"], 0.75, 0.55))
s["attempt"] = s["click"] & (rng.random(n) < np.where(s["is_promo"], 0.97, 0.90))


# --------------------------------------------------------- app_events
def make_events(mask, event_type, offset_seconds):
    d = s[mask]
    return pd.DataFrame({
        "user_id": d["user_id"].values,
        "session_id": d["session_id"].values,
        "event_type": event_type,
        "service": d["service"].values if event_type != "open_app" else None,
        "event_time": d["session_ts"].values + pd.to_timedelta(offset_seconds, unit="s"),
    })

events = pd.concat([
    make_events(np.ones(n, dtype=bool), "open_app", 0),
    make_events(s["view"].values, "view_service", 20),
    make_events(s["click"].values, "click_pay", 60),
], ignore_index=True).sort_values("event_time").reset_index(drop=True)
events.insert(0, "event_id", [f"E{i:08d}" for i in range(1, len(events) + 1)])


# -------------------------------------------------------- transactions
a = s[s["attempt"]].copy()

p_fail = 0.03 + np.where(a["service"] == "movie", 0.03, 0.0) \
    + np.where((a["service"] == "movie") & a["hour"].between(19, 21), 0.12, 0.0)
a["status"] = np.where(rng.random(len(a)) < p_fail, "failed", "success")
a["txn_time"] = a["session_ts"] + pd.to_timedelta(90, unit="s")

med = a["service"].map(AMOUNT_MEDIAN).values
amount = np.round(med * rng.lognormal(0, 0.6, len(a)), -3)
a["amount"] = np.maximum(amount, 1000).astype(int)

# gán merchant theo ngành của dịch vụ
a["merchant_id"] = None
for svc, cat_list in SERVICE_CATEGORY.items():
    if not cat_list:
        continue
    idx = a.index[a["service"] == svc]
    pool = merchants_clean[merchants_clean["category"].isin(cat_list)]["merchant_id"].values
    a.loc[idx, "merchant_id"] = rng.choice(pool, len(idx))

txns = a[["user_id", "merchant_id", "service", "amount", "status", "txn_time", "is_promo"]].copy()

# retry: 60% giao dịch fail được thử lại sau 1-5 phút
failed = txns[txns["status"] == "failed"]
retry = failed[rng.random(len(failed)) < 0.60].copy()
retry["txn_time"] = retry["txn_time"] + pd.to_timedelta(rng.integers(60, 300, len(retry)), unit="s")
retry["status"] = np.where(rng.random(len(retry)) < 0.85, "success", "failed")
retry["is_promo"] = False
txns = pd.concat([txns, retry], ignore_index=True).sort_values("txn_time").reset_index(drop=True)
txns.insert(0, "txn_id", [f"T{i:08d}" for i in range(1, len(txns) + 1)])

# voucher redemption: giao dịch thành công của phiên có voucher
redeem = txns[(txns["is_promo"]) & (txns["status"] == "success")]
promo_redemptions = pd.DataFrame({
    "redemption_id": [f"R{i:07d}" for i in range(1, len(redeem) + 1)],
    "user_id": redeem["user_id"].values,
    "voucher_id": rng.choice(promotions["voucher_id"].values, len(redeem)),
    "txn_id": redeem["txn_id"].values,
})
txns = txns.drop(columns=["is_promo"])


# ------------------------------------------ chèn LỖI DỮ LIỆU cố ý
# 1) giao dịch trùng ~0.5%
dups = txns.sample(frac=0.005, random_state=SEED)
txns = pd.concat([txns, dups], ignore_index=True)

# 2) status viết hoa/thường lẫn lộn ~2%
messy = rng.random(len(txns)) < 0.02
txns.loc[messy, "status"] = txns.loc[messy, "status"].apply(
    lambda x: rng.choice([x.upper(), x.capitalize()]))

# 3) user_id null trong events ~1%
events.loc[rng.random(len(events)) < 0.01, "user_id"] = None

# 4) category merchant không đồng nhất ~5%
messy_m = rng.random(len(merchants)) < 0.05
merchants.loc[messy_m, "category"] = merchants.loc[messy_m, "category"].str.lower()


# ------------------------------------------------------------- xuất file
tables = {
    "users": users,
    "merchants": merchants,
    "transactions": txns,
    "app_events": events,
    "promotions": promotions,
    "promo_redemptions": promo_redemptions,
}
for name, df in tables.items():
    df.to_csv(os.path.join(OUT_DIR, f"{name}.csv"), index=False)
    print(f"{name:20s} {len(df):>10,d} dòng")

print(f"\nĐã ghi {len(tables)} file vào thư mục '{OUT_DIR}/'")
