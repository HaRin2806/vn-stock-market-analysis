CREATE TABLE IF NOT EXISTS exchanges (
    exchange_id INTEGER PRIMARY KEY AUTOINCREMENT,
    exchange_name TEXT UNIQUE NOT NULL --HORSE, HNX, UPCOM
);

CREATE TABLE IF NOT EXISTS industries (
    industry_id INTEGER PRIMARY KEY AUTOINCREMENT,
    industry_name TEXT UNIQUE NOT NULL --Ngân hàng, Bất động sản, Bán lẻ
);

CREATE TABLE IF NOT EXISTS companies (
    symbol         TEXT PRIMARY KEY,      -- VNM, FPT, VCB...
    company_name    TEXT,
    industry_id     INTEGER,
    exchange_id     INTEGER,
    FOREIGN KEY (industry_id) REFERENCES industries(industry_id),
    FOREIGN KEY (exchange_id) REFERENCES exchanges(exchange_id)
);

CREATE TABLE IF NOT EXISTS ohlcv_daily (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    symbol TEXT NOT NULL,
    trade_date DATE NOT NULL,
    open REAL,
    high REAL,
    low REAL,
    close REAL,
    volume INTEGER,
    FOREIGN KEY (symbol) REFERENCES companies(symbol),
    UNIQUE (symbol, trade_date) --tránh trùng lặp khi nạp lại data
);

-- Index giúp query theo mã + thời gian nhanh hơn
CREATE INDEX IF NOT EXISTS idx_ohlcv_symbol_date ON ohlcv_daily(symbol, trade_date);