import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
from sqlalchemy import create_engine
from urllib.parse import quote_plus

username = "postgres"
password = quote_plus("kritisql@2754922")

engine = create_engine(
    f"postgresql+psycopg2://{username}:{password}@localhost:5432/cib_risk_analytics"
)

# print("PostgreSQL connection created")
# print("Libraries loaded successfully")
print("Python setup successful")

# Load fact_market into Pandas:---
query = "SELECT * FROM fact_market;"
market_df = pd.read_sql(query, engine)
print(market_df.head())
print(market_df.shape)
print(market_df.columns)
print(market_df.info())
print(market_df.isnull().sum())
print(market_df.describe())

market_df['date_id'] = pd.to_datetime(market_df['date_id'])
print(market_df.dtypes)

market_df['daily_return'] = market_df['close_price'].pct_change() * 100
print(market_df[['date_id', 'close_price', 'daily_return']].head(10))

print(market_df['daily_return'].describe())

volatility = market_df['daily_return'].std()             #Calculate Stock Volatility
print("Daily Volatility:", round(volatility, 2), "%") 

annualized_volatility = market_df['daily_return'].std() * np.sqrt(252)    #more useful annualized measure
print("Annualized Volatility:", round(annualized_volatility, 2), "%")

#Create JPMorgan Closing Price Chart:----
plt.figure(figsize=(10, 5))
plt.plot(market_df['date_id'], market_df['close_price'])
plt.title('JPMorgan Closing Price Trend')
plt.xlabel('Date')
plt.ylabel('Closing Price')
plt.xticks(rotation=45)
plt.tight_layout()
plt.show()

#Monthly Return Analysis:---
market_df['month'] = market_df['date_id'].dt.to_period('M')   
monthly_prices = market_df.groupby('month')['close_price'].agg(['first', 'last'])
monthly_prices['monthly_return'] = (
    (monthly_prices['last'] / monthly_prices['first']) - 1
) * 100
print(monthly_prices.head(10))

#Revenue & Net Income Analysis:----
financial_df = pd.read_sql(
    "SELECT * FROM fact_financials;",
    engine
)
print(financial_df.head())

metric_df = pd.read_sql(
    "SELECT * FROM dim_metric;",
    engine
)
print(metric_df.head())

financial_df = financial_df.merge(
    metric_df[['metric_id', 'metric_name']],
    on='metric_id',
    how='left'
)
print(financial_df['metric_name'].unique())
profit_df = financial_df[
    financial_df['metric_name'].isin([
        'Total Net Revenue',
        'Net Income'
    ])
]
profit_df = profit_df[
    ['financial_year', 'metric_name', 'value']
]
print(profit_df)

#Revenue vs Net Income Chart:----
financial_pivot = profit_df.pivot(
    index='financial_year',
    columns='metric_name',
    values='value'
)
print(financial_pivot)
plt.figure(figsize=(10, 5))
plt.plot(
    financial_pivot.index,
    financial_pivot['Total Net Revenue'],
    marker='o',
    label='Revenue'
)
plt.plot(
    financial_pivot.index,
    financial_pivot['Net Income'],
    marker='o',
    label='Net Income'
)
plt.title('Revenue vs Net Income')
plt.xlabel('Financial Year')
plt.ylabel('Value ($ millions)')
plt.legend()
plt.xticks(financial_pivot.index)
plt.tight_layout()
plt.show()

#ROE & CET1 Analysis:----
roe_cet1_df = financial_df[
    financial_df['metric_name'].isin([
        'ROE',
        'CET1 Capital Ratio - Standardized'
    ])
][['financial_year', 'metric_name', 'value']]
print(roe_cet1_df)
roe_cet1_pivot = roe_cet1_df.pivot(
    index='financial_year',
    columns='metric_name',
    values='value'
)
print(roe_cet1_pivot)
plt.figure(figsize=(10, 5))
plt.plot(
    roe_cet1_pivot.index,
    roe_cet1_pivot['ROE'],
    marker='o',
    label='ROE'
)
plt.plot(
    roe_cet1_pivot.index,
    roe_cet1_pivot['CET1 Capital Ratio - Standardized'],
    marker='o',
    label='CET1 Capital Ratio'
)
plt.title('ROE and CET1 Capital Ratio')
plt.xlabel('Financial Year')
plt.ylabel('Percentage')
plt.legend()
plt.xticks(roe_cet1_pivot.index)
plt.tight_layout()
plt.show()

#JPMorgan Return vs Treasury Yield:---
roe_cet1_df = financial_df[
    financial_df['metric_name'].isin([
        'ROE',
        'CET1 Capital Ratio - Standardized'
    ])
][['financial_year', 'metric_name', 'value']]
print(roe_cet1_df)

roe_cet1_pivot = roe_cet1_df.pivot(
    index='financial_year',
    columns='metric_name',
    values='value'
)
print(roe_cet1_pivot)

#plot the chart:---
plt.figure(figsize=(10, 5))
plt.plot(
    roe_cet1_pivot.index,
    roe_cet1_pivot['ROE'],
    marker='o',
    label='ROE'
)
plt.plot(
    roe_cet1_pivot.index,
    roe_cet1_pivot['CET1 Capital Ratio - Standardized'],
    marker='o',
    label='CET1 Capital Ratio'
)
plt.title('ROE and CET1 Capital Ratio')
plt.xlabel('Financial Year')
plt.ylabel('Percentage')
plt.legend()
plt.xticks(roe_cet1_pivot.index)
plt.tight_layout()
plt.show()

#JPMorgan Return vs 10-Year Treasury Yield:---
macro_df = pd.read_sql(
    "SELECT * FROM fact_macro;",
    engine
)
macro_df['month'] = pd.to_datetime(macro_df['month'])
monthly_prices = monthly_prices.reset_index()
monthly_prices['month'] = pd.to_datetime(
    monthly_prices['month'].astype(str)
)

monthly_analysis = monthly_prices.merge(
    macro_df[['month', 'avg_treasury_10y', 'fed_funds_rate']],
    on='month',
    how='inner'
)
print(monthly_analysis.head())

#plot the chart:----
plt.figure(figsize=(10, 5))
plt.plot(
    monthly_analysis['month'],
    monthly_analysis['monthly_return'],
    label='JPM Monthly Return'
)
plt.plot(
    monthly_analysis['month'],
    monthly_analysis['avg_treasury_10y'],
    label='10Y Treasury'
)
plt.title('JPMorgan Return vs 10-Year Treasury Yield')
plt.xlabel('Month')
plt.ylabel('Percentage')
plt.legend()
plt.xticks(rotation=45)
plt.tight_layout()
plt.show()

#statistical analysis: correlation between JPMorgan's monthly return and the 10-Year Treasury yield:---
correlation = monthly_analysis[
    ['monthly_return', 'avg_treasury_10y']
].corr()
print(correlation)

#To get just the correlation number:
corr_value = monthly_analysis['monthly_return'].corr(
    monthly_analysis['avg_treasury_10y']
)

print("Correlation:", round(corr_value, 3))

#Final Python Summary:----
print("Python Analysis Summary")
print("-----------------------")
print("Average Daily Return:", round(market_df['daily_return'].mean(), 2), "%")
print("Annualized Volatility:", round(annualized_volatility, 2), "%")
print("Treasury-JPM Correlation:", round(corr_value, 3))
print("\nData Period:")
print(market_df['date_id'].min(), "to", market_df['date_id'].max())

print("\nNumber of Market Records:", len(market_df))