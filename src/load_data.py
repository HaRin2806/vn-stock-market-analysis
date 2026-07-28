import sqlite3
from pathlib import Path
from datetime import datetime
from vnstock import Market

DB_PATH = Path(__file__).resolve().parent.parent / "data" / "vn_stock.db"
SCHEMA_PATH = Path(__file__).resolve().parent / "schema.sql"

SYMBOLS = {
    "VCB": ("Ngân hàng TMCP Ngoại thương VN", "Ngân hàng", "HOSE"),
    "TCB": ("Ngân hàng TMCP Kỹ thương VN", "Ngân hàng", "HOSE"),
    "VHM": ("Vinhomes", "Bất động sản", "HOSE"),
    "NVL": ("Novaland", "Bất động sản", "HOSE"),
    "MWG": ("Thế Giới Di Động", "Bán lẻ", "HOSE"),
    "PNJ": ("Phú Nhuận Jewelry", "Bán lẻ", "HOSE"),
    "GAS": ("PV Gas", "Năng lượng", "HOSE"),
    "POW": ("PV Power", "Năng lượng", "HOSE"),
    "FPT": ("FPT Corporation", "Công nghệ", "HOSE"),
    "CMG": ("CMC Corporation", "Công nghệ", "HOSE"),
}

START_DATE = "2023-01-01"
END_DATE = datetime.today().strftime("%Y-%m-%d")

def init_db(conn):
    with open(SCHEMA_PATH, "r", encoding="utf-8") as f:
        conn.executescript(f.read())
        
def seed_reference_tables(conn):
    cur = conn.cursor()
    exchanges = set(v[2] for v in SYMBOLS.values())
    industries = set(v[1] for v in SYMBOLS.values())
    
    for ex in exchanges:
        cur.execute("INSERT OR IGNORE INTO exchanges (exchange_name) VALUES (?)", (ex,))
    for ind in industries:
        cur.execute("INSERT OR IGNORE INTO industries (industry_name) VALUES (?)", (ind,)) 
    for symbol, (name, industry, exchange) in SYMBOLS.items():
        cur.execute("SELECT industry_id FROM industries WHERE industry_name = ?", (industry,))
        industry_id = cur.fetchone()[0]
        cur.execute("SELECT exchange_id FROM exchanges WHERE exchange_name = ?", (exchange,))
        exchange_id = cur.fetchone()[0]
        cur.execute(
            """INSERT OR IGNORE INTO companies (symbol, company_name, industry_id, exchange_id)
               VALUES (?, ?, ?, ?)""",
            (symbol, name, industry_id, exchange_id),
        )
    conn.commit()      
    
def fetch_and_load_ohlcv(conn):
    market = Market()
    cur = conn.cursor()

    for symbol in SYMBOLS:
        print(f"Đang tải dữ liệu cho {symbol}...")

        try:
            df = market.equity(symbol).ohlcv(
                start=START_DATE,
                end=END_DATE,
                interval="1D",
                count=None
            )
        except Exception as e:
            print(f"  Lỗi khi tải {symbol}: {e}")
            continue

        if df is None or df.empty:
            print(f"  Không có dữ liệu cho {symbol}")
            continue

        print(df.head())
        print(df.columns)

        for _, row in df.iterrows():
            cur.execute(
                """
                INSERT OR IGNORE INTO ohlcv_daily
                (symbol, trade_date, open, high, low, close, volume)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    symbol,
                    str(row["time"]),
                    row["open"],
                    row["high"],
                    row["low"],
                    row["close"],
                    row["volume"],
                ),
            )

        conn.commit()
        print(f"Đã nạp {len(df)} dòng cho {symbol}")
        
def main():
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    init_db(conn)
    seed_reference_tables(conn)
    fetch_and_load_ohlcv(conn)
    conn.close()
    print("Hoàn tất nạp dữ liệu vào", DB_PATH)


if __name__ == "__main__":
    main()