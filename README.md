# VN-Index Stock Market Analysis

## 1. Business Problem
Nhà đầu tư cá nhân tại Việt Nam thường thiếu công cụ để theo dõi và so sánh hiệu suất cổ phiếu một cách có hệ thống giữa các ngành. Project này xây dựng một pipeline phân tích end-to-end - từ thu thập dữ liệu, lưu trữ có cấu trúc, đến trực quan hóa - nhằm trả lời các câu hỏi như:

    * Giá hiện tại của từng cổ phiếu là bao nhiêu?
    * Cổ phiếu nào có mức sinh lời và rủi ro tốt nhất?
    * Ngành nào ổn định hơn để đầu tư dài hạn?
    * Xu hướng và thanh khoản của từng cổ phiếu thay đổi như thế nào theo thời gian?

## 2. Data Source
* Source: vnstock Python library
* Market: HOSE, HNX, UPCOM
* Frequency: Daily OHLCV

## 3. Data Collection
- Thu thập dữ liệu giá OHLCV (Open, High, Low, Close, Volume) của 10 mã cổ phiếu thuộc 5 ngành: Ngân hàng, Bất động sản, Bán lẻ, Năng lượng, Công nghệ.
- Khoảng thời gian: 2023-01-03 đến 2026-07-28
- Tổng số bản ghi: 8870
- Script thu thập: `src/load_data.py`, nạp trực tiếp vào SQLite qua `sqlite3`.

## 4. Data Cleaning
- Không phát hiện missing values.
- Không phát hiện duplicate records.
- Không có bản ghi có giá Open hoặc Close nhỏ hơn hoặc bằng 0.
- Chuẩn hóa định dạng ngày và kiểu dữ liệu trước khi lưu vào SQLite.

## 5. Database Design (SQL)
![ERD Diagram](docs/erd_diagram.png)

Thiết kế 4 bảng chuẩn hóa (`exchanges`, `industries`, `companies`, `ohlcv_daily`)
thay vì 1 bảng phẳng, nhằm:
- Tránh lặp lại dữ liệu tĩnh (tên ngành, sàn giao dịch) ở mỗi dòng giá
- Dễ mở rộng khi thêm mã cổ phiếu hoặc ngành mới
- Thể hiện tư duy thiết kế database quan hệ khi phỏng vấn

## 6. Exploratory Data Analysis
![Price Distribution](dashboard/screenshots/eda_boxplot.png)

Dữ liệu bao gồm 10 cổ phiếu thuộc 5 ngành trong giai đoạn từ 2023 đến 2026. Phân phối giá cho thấy sự khác biệt đáng kể giữa các nhóm ngành, trong đó VHM có mức giá cao nhất còn NVL và POW thuộc nhóm giá thấp. Dữ liệu không có giá trị thiếu hay bất thường, phù hợp cho các phân tích thống kê và time series.

## 7. SQL Analysis - Business Questions
Thực hiện 10 câu SQL trong `src/queries.sql`, sử dụng window function (ROW_NUMBER, LAG, RANK), CTE, subquery và JOIN nhiều bảng.

| #  | Business Question              | SQL Technique         |
| -- | ------------------------------ | --------------------- |
| 1  | Latest closing price           | ROW_NUMBER()          |
| 2  | 30-day price change            | LAG()                 |
| 3  | Highest volatility             | CTE + STDDEV          |
| 4  | Industry volatility            | JOIN + Subquery       |
| 5  | Golden Cross detection         | Window Function + LAG |
| 6  | Most liquid stocks             | GROUP BY + RANK()     |
| 7  | Industry quarterly performance | CTE + JOIN            |
| 8  | Sharpe-like ratio              | Nested CTE            |
| 9  | Longest winning streak         | Gaps & Islands        |
| 10 | Top gainers by month           | Window Function       |


Chi tiết đầy đủ: [`notebooks/03_sql_analysis.ipynb`](notebooks/03_sql_analysis.ipynb)

## 8. Time Series & Dashboard

Dashboard Power BI gồm: KPI card giá & % thay đổi, line chart xu hướng giá (có slicer chọn mã), bar chart so sánh lợi nhuận theo ngành/quý, bảng xếp hạng thanh khoản.

## 9. Key Insights
- NVL có độ biến động giá (volatility) cao nhất (2.8569), trong khi VCB là cổ phiếu ổn định nhất.
- Ngành Ngân hàng có volatility trung bình thấp nhất (1.6220), phù hợp với chiến lược đầu tư dài hạn.
- TCB đạt Sharpe-like ratio cao nhất (0.0594), cho thấy hiệu quả sinh lời trên mỗi đơn vị rủi ro tốt nhất trong nhóm phân tích.
- NVL có thanh khoản cao nhất với trung bình hơn 20 triệu cổ phiếu/phiên, trong khi CMG có thanh khoản thấp nhất.
- Phân tích Golden Cross phát hiện 96 tín hiệu MA20 cắt lên MA50 trong toàn bộ giai đoạn dữ liệu, phản ánh nhiều thời điểm đảo chiều xu hướng tăng của các cổ phiếu.

## 10. Limitations
- Dữ liệu giới hạn 10 mã cổ phiếu, chưa đại diện toàn bộ thị trường VN-Index.
- Chưa tính đến sự kiện đặc biệt như chia cổ tức, tách cổ phiếu, có thể làm lệch dữ liệu giá lịch sử.
- Volatility tính bằng độ lệch chuẩn đơn giản, chưa dùng mô hình tài chính chuyên sâu hơn (GARCH, v.v.).

## 11. Future Improvements
- Xây dựng mô hình dự báo giá bằng Prophet, ARIMA hoặc LSTM.
- Tích hợp dữ liệu tài chính từ Vietstock hoặc FiinPro.
- Tự động cập nhật dữ liệu hằng ngày bằng Airflow hoặc GitHub Actions.
- Triển khai dashboard trực tuyến bằng Power BI Service hoặc Streamlit.
- Bổ sung các chỉ báo kỹ thuật như RSI, MACD và Bollinger Bands.

---
**Tech stack:** 
Python
Pandas
NumPy
SQLite
SQL (Window Functions, CTE, JOIN, Subquery)
Power BI
Matplotlib
vnstock API
Git & GitHub