# Dự án Analytics Engineering: Ví điện tử

> 🇬🇧 English version: [README.md](README.md)

Dự án analytics engineering từ đầu đến cuối trên **bộ dữ liệu ví điện tử giả lập** (thanh toán QR, chuyển tiền, nạp tiền điện thoại, hóa đơn, vé phim, vé xe buýt, voucher). Dự án biến dữ liệu thô nhiều lỗi thành các model đã được kiểm thử và có tài liệu, trả lời các câu hỏi kinh doanh với **một định nghĩa duy nhất cho mỗi chỉ số**, và trình bày bằng dashboard 5 trang.

> ⚠️ **Toàn bộ dữ liệu là giả lập**, sinh bằng `data_generation/generate_wallet_data.py` (seed cố định, chạy lại ra đúng kết quả). Đây không phải dữ liệu thật của bất kỳ công ty nào. Các lỗi dữ liệu và quy luật hành vi được cài có chủ đích để việc kiểm thử và phân tích có cái để tìm.

**Công nghệ:** DuckDB · dbt (dbt-duckdb) · SQL (CTE, window function) · Python (Faker, pandas, numpy) · Looker Studio · Git/GitHub

**Dashboard:** [Mở dashboard Looker Studio](<https://datastudio.google.com/reporting/87b69c92-7bc9-4649-9d97-3cc5cbc53768>) · [Bản PDF](docs/dashboard.pdf)

---

## Vì sao làm dự án này

Khi mỗi team tự định nghĩa KPI theo cách riêng (ví dụ *người dùng active*), cùng một câu hỏi sẽ ra nhiều con số khác nhau. Mục tiêu của dự án là công việc của Analytics Engineer: **định nghĩa chỉ số một lần, mô hình hóa dữ liệu với grain rõ ràng, kiểm thử và ghi tài liệu**, để analyst, dashboard và trợ lý AI đều nhận cùng một câu trả lời.

## Tóm tắt dữ liệu

| Hạng mục | Giá trị |
|---|---|
| Thời gian | 24 tháng (11/2024 đến 10/2026), có mùa vụ (11/11, 12/12, Tết) |
| Người dùng | 20.000 |
| Lượt thử giao dịch | 185.761 dòng thô (184.837 sau khi bỏ trùng) |
| App events | 985.237 |
| Dịch vụ | QR, chuyển tiền, nạp ĐT, hóa đơn, vé phim, vé xe |

## Kiến trúc
![dbt lineage graph](docs/lineage.jpg)
```
raw (CSV -> DuckDB schema `raw`)        không bao giờ sửa
   │
   ▼
staging  (stg_*, view)                  làm sạch: bỏ trùng, chuẩn hóa, ép kiểu
   │
   ▼
marts    (dim_*, fct_*, bảng)           grain rõ ràng, dùng lại được, có test và tài liệu
   │
   ▼
metrics  (metric_*, bảng)               các câu hỏi kinh doanh thành model dùng lại được, có test
   │
   ▼
BI / notebook                           dashboard và phân tích đọc từ metrics, không đọc dữ liệu thô
```

| Model | Grain (một dòng = ?) |
|---|---|
| `dim_users` | một người dùng |
| `dim_merchants` | một merchant |
| `fct_transactions` | một **lần thử** giao dịch (gồm cả giao dịch fail và thử lại) |
| `fct_app_events` | một sự kiện trong app |
| `fct_user_monthly_activity` | một người dùng × một tháng có ít nhất 1 giao dịch thành công |

## Nhật ký chất lượng dữ liệu

Tìm ra khi khám phá dữ liệu và xử lý ở lớp staging (dữ liệu raw không bị sửa):

| # | Vấn đề | Bảng | Quy mô | Cách xử lý |
|---|---|---|---|---|
| 1 | `txn_id` bị trùng | transactions | 924 dòng | giữ một dòng mỗi `txn_id` |
| 2 | `status` viết hoa/thường lẫn lộn | transactions | ~2% | `lower(trim(status))` |
| 3 | Thiếu `user_id` | app_events | 9.860 dòng (~1%) | giữ lại và gắn cờ `is_user_missing` (vẫn thuộc về một session nên dùng được cho funnel theo phiên); loại khỏi chỉ số theo người dùng |
| 4 | `category` viết không nhất quán | merchants | 22 merchant | chuẩn hóa về 6 ngành |

Không phải lỗi: `merchant_id` null ở mọi giao dịch `transfer` (chuyển tiền P2P không có merchant).

## Kiểm thử

**84 test tự động** (`dbt test`): `unique`, `not_null`, `accepted_values`, `relationships`, cộng các test riêng cho quy tắc nghiệp vụ và grain:

- không có giao dịch trước ngày đăng ký
- voucher chỉ gắn với giao dịch thành công
- số tiền luôn dương
- JOIN voucher không làm đổi số dòng của `fct_transactions`
- `fct_user_monthly_activity` chỉ có một dòng cho mỗi người dùng mỗi tháng
- logic chỉ số: MAU theo định nghĩa B không bao giờ thấp hơn định nghĩa A, retention luôn nằm trong khoảng 0 đến 1, và một bước funnel không thể có thêm phiên so với bước trước
- voucher redemptions in `metric_voucher_intensity` add up exactly to the redemptions in the source (41,425)
  
Test thiếu `user_id` ở `stg_app_events` được đặt mức `warn` thay vì `error` có chủ đích: đây là vấn đề đã biết, đã ghi nhận và được xử lý ở các lớp sau.

## Định nghĩa chỉ số

| Chỉ số | Định nghĩa |
|---|---|
| Active user (A, **đề xuất làm chuẩn**) | có ít nhất một giao dịch **thành công** trong tháng |
| Active user (B) | có ít nhất một giao dịch, bất kể trạng thái |
| Active user (C) | có mở app (chỉ tính event có `user_id`) |
| Retention tháng *k* | tỷ lệ người trong cohort có ≥ 1 giao dịch thành công ở tháng thứ *k* sau tháng đăng ký. Mẫu số chỉ gồm người đã đủ thời gian quan sát (tránh sai lệch do dữ liệu bị cắt cuối kỳ) |
| Funnel | `open_app → view_service → click_pay → giao dịch thành công`, đếm theo **phiên** (thành công là giao dịch của cùng user và dịch vụ trong vòng 120 giây sau khi bấm) |
| Thử lại | giao dịch kế tiếp của cùng user và dịch vụ trong vòng 10 phút sau một giao dịch fail gốc |
| Tỷ lệ fail | số lượt fail ÷ tất cả lượt thử (gồm cả thử lại), luôn tính bằng `SUM(fail) / SUM(lượt thử)` ở lớp BI, không lấy trung bình của các tỷ lệ |

## Tầng metric

Mỗi câu hỏi kinh doanh được cài **đúng một lần** thành model dbt trong `models/metrics/`, nên mọi dashboard, analyst hay trợ lý AI đều đọc cùng một con số:

| Model | Trả lời câu hỏi |
|---|---|
| `metric_mau_by_definition` | MAU thay đổi bao nhiêu theo định nghĩa "active"? |
| `metric_monthly_gmv` | GMV, số giao dịch trên mỗi người dùng (mùa vụ) và tăng trưởng YoY |
| `metric_activation` | Người dùng mới mất bao lâu để có giao dịch thành công đầu tiên? (tóm tắt) |
| `metric_activation_buckets` | Cùng câu hỏi trên dưới dạng phân bố: cùng ngày, 1-3, 4-7, 8-30, 31+ ngày, chưa từng |
| `metric_funnel` | Phiên rớt nhiều nhất ở đâu giữa mở app và thanh toán? |
| `metric_retention` | Retention theo kênh đăng ký và theo cohort tháng đăng ký |
| `metric_cross_service` / `metric_service_adoption` | Người dùng nhiều dịch vụ có giữ chân tốt hơn không? |
| `metric_payment_failure` | Tỷ lệ fail theo dịch vụ và theo giờ |
| `metric_retry` | Người dùng có thử lại sau khi fail không, và có thành công không? |
| `metric_voucher_by_age` | Ai dùng voucher, và giá trị giao dịch có đổi không? |
| `metric_voucher_intensity` | Lượt dùng voucher tập trung ở nhóm người dùng nào? |

## Dashboard

Dashboard Looker Studio 5 trang đọc các bảng metric đã xuất (`exports/*.csv`). Tiêu đề mỗi trang là một kết luận, và mỗi trang có hộp "Reading this page" gồm phát hiện, hành động gợi ý và giới hạn.

[Mở dashboard](<https://datastudio.google.com/reporting/87b69c92-7bc9-4649-9d97-3cc5cbc53768>) · [Bản PDF](docs/dashboard.pdf)

| Tổng quan | Activation & funnel |
|---|---|
| ![Tổng quan](docs/dashboard_1_overview.png) | ![Activation](docs/dashboard_2_activation_funnel.png) |

| Retention | Sức khỏe thanh toán |
|---|---|
| ![Retention](docs/dashboard_3_retention.png) | ![Thanh toán](docs/dashboard_4_payments.png) |

![Khuyến mãi](docs/dashboard_5_promotion.png)

Các lựa chọn thiết kế đáng chú ý:
- Tỷ lệ luôn tính bằng `SUM(tử số) / SUM(mẫu số)` (ví dụ `SUM(n_failed) / SUM(n_attempts)`), không lấy trung bình các tỷ lệ theo dòng, để nhóm lớn và nhóm nhỏ được tính đúng trọng số.
- Heatmap retention để trống các cohort gần đây ở những tháng chưa quan sát được, thay vì hiện 0%.
- Trục bắt đầu từ 0 khi so sánh các cột (ví dụ giá trị giao dịch có và không có voucher).

## Phát hiện chính

1. **"Active user" mơ hồ.** Đếm theo mở app ra MAU cao hơn 11 đến 18% so với đếm giao dịch thành công (11/2025: 4.270 so với 3.805; 10/2026: 6.450 so với 5.443). Cần một định nghĩa chuẩn. Đề xuất: A cho báo cáo kinh doanh, C cho phân tích mức độ tương tác.
2. **Chỗ rớt lớn nhất của funnel là giữa xem dịch vụ và bấm thanh toán:** 450.066 phiên → 337.833 xem (75,1%) → 197.338 bấm thanh toán (58,4%) → 172.463 thành công (87,4%).
3. **Kênh đăng ký quyết định retention.** Retention tháng 1: referral 75,3%, organic 68,7%, partner 59,1%, ads 47,2%. Quảng cáo mang về nhiều người nhưng khoảng một nửa không quay lại.
4. **Vé phim fail gấp khoảng 3 lần vào giờ cao điểm:** 17,9% lúc 19:00 đến 21:59 so với 6,1% giờ khác, trong khi các dịch vụ còn lại quanh 3%. Gợi ý vấn đề quá tải ở một dịch vụ, không phải lỗi chung của ví.
5. **Khoảng 40% giao dịch fail gốc không được thử lại trong 10 phút** (6.903 giao dịch fail gốc); trong số người thử lại, 84,9% thành công.
6. **Người dùng nhiều dịch vụ giữ chân tốt hơn:** retention tháng 1 là 72,8% so với 59,9% của người dùng một dịch vụ (41,5% người dùng có giao dịch dùng từ 2 dịch vụ). Đây là tương quan, chưa chứng minh nhân quả.
7. **Activation:** median 4 ngày đến giao dịch thành công đầu tiên (p90 = 30 ngày). Trong số người có giao dịch, 19,1% giao dịch ngay ngày đăng ký và 64,7% trong 7 ngày; 2,3% tất cả người dùng chưa từng giao dịch.
8. **Mùa vụ lộ ra khi loại bỏ yếu tố tăng trưởng:** số giao dịch trên mỗi người dùng active tăng từ ~2,1 lên 2,35 đến 2,47 vào tháng 11, 12, 1, 2.
9. **Voucher nghiêng về người trẻ:** 38,2% giao dịch thành công của nhóm 18-24 dùng voucher so với ~16% ở các nhóm khác. Giá trị giao dịch gần như bằng nhau khi có hoặc không có voucher (263.686 so với 266.862 VND).
10. **Việc dùng voucher tập trung:** khoảng 10% người dùng voucher (từ 6 lượt trở lên) chiếm ~28% tổng lượt dùng, và 119 người dùng từ 11 lượt trở lên. Đây là manh mối để rà soát điều kiện, chưa phải bằng chứng lạm dụng, vì người dùng voucher nhiều cũng giao dịch nhiều hơn.

## Hạn chế

- Dữ liệu giả lập: các quy luật do mình cài, nên kết quả thể hiện phương pháp chứ không phải hành vi thật.
- Phân tích voucher chỉ thấy voucher *đã dùng*, không thấy voucher được tặng mà bỏ qua, nên muốn kết luận nhân quả cần A/B test. `start_date`/`end_date` của voucher là ngẫu nhiên và không được dùng.
- ~1% click event thiếu `user_id` nên bước cuối của funnel bị thấp hơn thực tế một chút.
- Tỷ lệ "chưa từng giao dịch" (2,3%) hơi cao với người đăng ký ở những tuần cuối kỳ.
- "Không thử lại" nghĩa là không có lần thử mới cho cùng dịch vụ trong 10 phút; một số người có thể quay lại sau.
- Dashboard đọc bản CSV tĩnh, nên không tự cập nhật khi model thay đổi. Chưa có semantic layer hay orchestration (xem Roadmap).

## Cách chạy

Cần Python 3.9 đến 3.12 (dbt-duckdb có thể chưa hỗ trợ các bản Python mới nhất). Chạy mọi lệnh từ thư mục gốc của dự án.

```bash
pip install -r requirements.txt

python data_generation/generate_wallet_data.py   # 1. sinh CSV giả lập vào raw_data/
python scripts/load_raw.py                       # 2. nạp CSV vào DuckDB (schema raw)

dbt build                                        # 3. chạy toàn bộ model và test
python scripts/export_metrics.py                 #    xuất bảng metric ra exports/*.csv cho dashboard
dbt docs generate && dbt docs serve              # 4. xem tài liệu và sơ đồ lineage
```

Phần khám phá dữ liệu kèm toàn bộ kết quả nằm ở `notebooks/01_exploration_and_analysis.ipynb`.

Vì dùng seed cố định (`42`), ai chạy cũng ra đúng dữ liệu và đúng các con số ở trên.

## Cấu trúc dự án

```
├── data_generation/generate_wallet_data.py   script sinh dữ liệu giả lập
├── scripts/load_raw.py                        nạp CSV vào DuckDB
├── scripts/export_metrics.py                  xuất bảng metric ra CSV
├── models/
│   ├── staging/                               model stg_*, sources, test
│   ├── marts/                                 model dim_*, fct_*, test, tài liệu
│   └── metrics/                               model metric_* (các câu hỏi kinh doanh)
├── tests/                                     test riêng (quy tắc nghiệp vụ)
├── exports/                                   bảng metric dạng CSV (đầu vào của dashboard)
├── docs/                                      sơ đồ lineage và ảnh chụp dashboard
└── notebooks/01_exploration_and_analysis.ipynb
```

## Roadmap

- [x] Tầng metric: các câu hỏi kinh doanh thành model dbt có test
- [x] Dashboard 5 trang: Tổng quan, Activation & Funnel, Retention, Sức khỏe thanh toán, Khuyến mãi
- [ ] Semantic layer (ví dụ dbt Semantic Layer / MetricFlow) để công cụ BI và trợ lý AI truy vấn chỉ số theo tên
- [ ] Đánh giá LLM trả lời câu hỏi bằng text-to-SQL trên các marts và ghi lại định nghĩa nào còn thiếu khiến AI trả lời sai
- [ ] Orchestration (Airflow / n8n) và CI chạy `dbt build` cho mỗi pull request

---

*Tác giả: Nhi Nguyen Tran Thao 
