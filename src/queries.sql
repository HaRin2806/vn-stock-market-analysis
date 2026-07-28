-- 1. Giá đóng cửa gần nhất của mỗi mã cổ phiếu
-- Business question: Giá hiện tại của từng mã là bao nhiêu?
-- Kỹ thuật: Window function (ROW_NUMBER)

WITH lastest_price AS (
    SELECT
        symbol,
        trade_date,
        close,
        ROW_NUMBER() OVER (PARTITION BY symbol ORDER BY trade_date DESC) AS rn 
    FROM ohlcv_daily
)
SELECT c.symbol, c.company_name, i.industry_name, lp_trade_date, lp.close
FROM lastest_price lp
JOIN companies c ON c.symbol = lp.symbol
JOIN industries i ON i.industry_id = c.industry_id
WHERE lp.rn = 1
ORDER BY lp.close DESC;

-- 2. % thay đổi giá so với 30 phiên trước, theo từng mã
-- Business question: Mã nào tăng/giảm mạnh nhất trong 30 phiên gần nhất?
-- Kỹ thuật: Window function (LAG)

WITH ranked AS (
    SELECT
        symbol,
        trade_date,
        close,
        ROW_NUMBER() OVER (PARTITION BY symbol ORDER BY trade_date DESC) AS rn
    FROM ohlcv_daily
),
latest_vs_30 AS (
    SELECT
        symbol,
        MAX(CASE WHEN rn = 1 THEN close END) AS close_latest,
        MAX(CASE WHEN rn = 30 THEN close END) AS close_30d_ago
    FROM ranked
    WHERE rn IN (1, 30)
    GROUP BY symbol
)
SELECT 
    symbol,
    close_latest,
    close_30d_ago,
    ROUND((close_latest - close_30d_ago) * 100.0 / close_30d_ago, 2) AS pct_change_30d 
FROM latest_vs_30
ORDER BY pct_change_30d DESC;


-- 3. Volatility (độ lệch chuẩn % thay đổi giá theo ngày) từng mã
-- Business question: Mã nào biến động (rủi ro) cao nhất?
-- Kỹ thuật: CTE + hàm thống kê

WITH daily_return AS (
    SELECT
        symbol,
        trade_date,
        (close - LAG(close) OVER (PARTITION BY symbol ORDER BY trade_date))
            / LAG(close) OVER (PARTITION BY symbol ORDER BY trade_date)* 100 AS pct_return
    FROM ohlcv_daily
)
SELECT
    symbol,
    ROUND(AVG(pct_return), 4) AS avg_daily_return,
    ROUND(
        SQRT(AVG(pct_return * pct_return) - AVG(pct_return) * AVG(pct_return)), 4
    ) AS volatility_stddev
FROM daily_return
WHERE pct_return IS NOT NULL
GROUP BY symbol
ORDER BY volatility_stddev DESC;


-- 4. Volatility trung bình theo NGÀNH (so sánh giữa các ngành)
-- Business question: Ngành nào ổn định nhất để đầu tư dài hạn?
-- Kỹ thuật: JOIN nhiều bảng + subquery

SELECT 
    i.industry_name,
    ROUND(AVG(vol.volatility_stddev), 4) AS avg_industry_volatility
FROM (
    SELECT
        symbol,
        (
            SELECT SQRT(AVG(r.pct_return * r.pct_return) - AVG(r.pct_return) * AVG(r.pct_return))
            FROM (
                SELECT
                    (close - LAG(close) OVER (ORDER BY trade_date))
                        / LAG(close) OVER (ORDER BY trade_date) * 100 AS pct_return
                FROM ohlcv_daily o2
                WHERE o2.symbol = o1.symbol
            ) r
        ) AS volatility_stddev
    FROM (SELECT DISTINCT symbol FROM ohlcv_daily) o1
) vol
JOIN companies c ON c.symbol = vol.symbol
JOIN industries i ON i.industry_id = c.industry_id
GROUP BY i.industry_name
ORDER BY avg_industry_volatility ASC;

-- 5. Moving Average 20 & 50 ngày, kèm tín hiệu Golden Cross
-- Business question: Mã nào vừa xuất hiện tín hiệu MA20 cắt lên MA50?
-- Kỹ thuật: Window function (AVG OVER ROWS BETWEEN)

WITH ma AS (
    SELECT
        symbol,
        trade_date,
        close,
        AVG(close) OVER (
            PARTITION BY symbol ORDER BY trade_date
            ROWS BETWEEN 19 PRECEDING AND CURRENT ROW 
        ) AS ma20,
        AVG(close) OVER (
            PARTITION BY symbol ORDER BY trade_date
            ROWS BETWEEN 49 PRECEDING AND CURRENT ROW
        ) AS ma50 
    FROM ohlcv_daily
)
SELECT symbol, trade_date, close, ROUND(ma20, 2) AS ma20, ROUND(ma50, 2) AS ma50,
    CASE WHEN ma20 > ma50 THEN 'Trên MA50' ELSE 'Dưới MA50' END AS signal
FROM ma
WHERE trade_date = (SELECT MAX(trade_date) FROM ohlcv_daily)
ORDER BY symbol;

-- 6. Thanh khoản (khối lượng giao dịch trung bình) — xếp hạng top mã
-- Business question: Mã nào thanh khoản tốt nhất (dễ mua/bán)?
-- Kỹ thuật: GROUP BY + RANK()

SELECT
    symbol,
    ROUND(AVG(volume), 0) AS avg_volume,
    RANK() OVER (ORDER BY AVG(volume) DESC) AS liquidity_rank
FROM ohlcv_daily
GROUP BY symbol
ORDER BY liquidity_rank;

-- 7. So sánh hiệu suất (lợi nhuận) giữa các ngành theo quý
-- Business question: Ngành nào tăng trưởng tốt nhất mỗi quý?
-- Kỹ thuật: CTE + strftime + JOIN

WITH quarterly AS (
    SELECT
        symbol,
        strftime('%Y', trade_date) || '-Q' ||
            ((CAST(strftime('%m', trade_date) AS INTEGER) -1) / 3 + 1) AS quarter,
        FIRST_VALUE(close) OVER (
            PARTITION BY symbol, strftime('%Y', trade_date) || '-Q' ||
                ((CAST(strftime('%m', trade_date) AS INTEGER) - 1) / 3 + 1)
            ORDER BY trade_date
        ) AS open_price,
        LAST_VALUE(close) OVER (
            PARTITION BY symbol, strftime('%Y', trade_date) || '-Q' ||
                ((CAST(strftime('%m', trade_date) AS INTEGER) -1) / 3 + 1)
            ORDER BY trade_date
            ROWS BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING
        ) AS close_price
    FROM ohlcv_daily
)
SELECT DISTINCT
    i.industry_name,
    q.quarter,
    ROUND(AVG((q.close_price - q.open_price) * 100 / q.open_price), 2) AS avg_quarterly_return_pct
FROM quarterly q 
JOIN companies c ON c.symbol = q.symbol
JOIN industries i ON i.industry_id = c.industry_id
GROUP BY i.industry_name, q.quarter
ORDER BY q.quarter, avg_quarterly_return_pct DESC;    


-- 8. Sharpe-like ratio (lợi nhuận trung bình / volatility) — câu hỏi tự thêm
-- Business question: Cổ phiếu nào có tỷ suất sinh lời/rủi ro tốt nhất?
-- Kỹ thuật: CTE lồng nhau

WITH daily_return AS (
    SELECT 
        symbol,
        (close - LAG(close) OVER (PARTITION BY symbol ORDER BY trade_date))
            / LAG(close) OVER (PARTITION BY symbol ORDER BY trade_date) * 100 AS pct_return
    FROM ohlcv_daily
),
stats AS (
    SELECT
        symbol,
        AVG(pct_return) AS avg_return,
        SQRT(AVG(pct_return * pct_return) - AVG(pct_return) * AVG(pct_return)) AS stddev_return
    FROM daily_return
    WHERE pct_return IS NOT NULL
    GROUP BY symbol
)
SELECT
    symbol,
    ROUND(avg_return, 4) AS avg_daily_return,
    ROUND(stddev_return, 4) AS volatility,
    ROUND(avg_return / NULLIF(stddev_return, 0), 4) AS sharpe_like_ratio
FROM stats
ORDER BY sharpe_like_ratio DESC;

-- 9. Số ngày tăng giá liên tiếp dài nhất mỗi mã 
-- Business question: Mã nào có chuỗi tăng giá ấn tượng nhất gần đây?
-- Kỹ thuật: Window function + gaps-and-islands technique

WITH price_direction AS (
    SELECT
        symbol,
        trade_date,
        CASE WHEN close > LAG(close) OVER (PARTITION BY symbol ORDER BY trade_date)
            THEN 1 ELSE 0 END AS is_up
    FROM ohlcv_daily
),
streak_group AS (
    SELECT
        symbol,
        trade_date,
        is_up,
        ROW_NUMBER() OVER (PARTITION BY symbol ORDER BY trade_date)
            - ROW_NUMBER() OVER (PARTITION BY symbol, is_up ORDER BY trade_date) AS grp
    FROM price_direction
)
SELECT symbol, COUNT(*) AS max_up_streak_days
FROM streak_group
WHERE is_up = 1
GROUP BY symbol, grp
ORDER BY max_up_streak_days DESC
LIMIT 10;

-- 10. Ngành nào ít biến động giá nhất trong 6 tháng gần đây
-- Business question: Ngành nào phù hợp nhà đầu tư ưa an toàn trong 6 tháng qua?
-- Kỹ thuật: subquery lọc theo thời gian + JOIN

WITH recent_return AS (
    SELECT
        symbol,
        (close - LAG(close) OVER (PARTITION BY symbol ORDER BY trade_date))
            / LAG(close) OVER (PARTITION BY symbol ORDER BY trade_date) * 100 AS pct_return
    FROM ohlcv_daily
    WHERE trade_date >= date((SELECT MAX(trade_date) FROM ohlcv_daily), '-6 months')
)
SELECT
    i.industry_name,
    ROUND(SQRT(AVG(rr.pct_return * rr.pct_return) - AVG(rr.pct_return) * AVG(rr.pct_return)), 4)
        AS volatility_6m
FROM recent_return rr 
JOIN companies c ON c.symbol = rr.symbol
JOIN industries i ON i.industry_id = c.industry_id
WHERE rr.pct_return IS NOT NULL
GROUP BY i.industry_name
ORDER BY volatility_6m ASC;