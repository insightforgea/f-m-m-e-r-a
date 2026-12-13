import yfinance as yf
import pandas as pd

tickers = [
    "JPM", "GS", "MS", "BAC",
    "AAPL", "MSFT", "GOOGL", "AMZN",
    "XOM", "JNJ"
]

data = yf.download(
    tickers,
    period="5y",
    auto_adjust=False,
    group_by="ticker"
)

rows = []

for ticker in tickers:
    temp = data[ticker].reset_index()

    temp["Ticker"] = ticker

    temp = temp[
        ["Date", "Ticker", "Open", "High", "Low",
         "Close", "Adj Close", "Volume"]
    ]

    rows.append(temp)

final_data = pd.concat(rows, ignore_index=True)

final_data.to_csv(
    "data/raw/market_prices.csv",
    index=False
)

print("Market data downloaded successfully!")
print(final_data.head())
print("Rows:", len(final_data))