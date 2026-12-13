----   ***CIB FINANCE AND INTELLIGENCE & RISK ANALYTICS PROJECT**** -----

--PostgreSQL — Database Creation, Star Schema & Data Loading

/*
1. Create Database:--
.Objective:--
.Create a dedicated PostgreSQL database for the CIB and Risk Analytics project.
.Database name: "CIB_Risk_Analytics" */

CREATE DATABASE CIB_Risk_Analytics;
---

/*
2. Create "dim_company" :--
.Objective:--
.Store basic information about companies.
."company_id"acts as the primary key.
.JPM is initially added as the company. */

CREATE TABLE dim_company (
    company_id VARCHAR(10) PRIMARY KEY,
    company_name VARCHAR(100) NOT NULL,
    ticker VARCHAR(20),
    sector VARCHAR(100)
);

--Insert JPM
INSERT INTO dim_company(company_id, company_name, ticker, sector)
VALUES('JPM', 'JPMorgan Chase & Co.', 'JPM', 'Financial Services');

--Verify
SELECT *
FROM dim_company;

/*
3. Create "dim_date"
.Objective:--
.Create a centralized date dimension.
.Store year, month, quarter, day and weekday information.
.Automatically generate dates instead of manually inserting them.   */

CREATE TABLE dim_date (
    date_id DATE PRIMARY KEY,
    year INT,  
    month INT,
    month_name VARCHAR(20),
    quarter INT,
    day INT,
    day_of_week INT,
    day_name VARCHAR(20)
);

--Populate Date Dimension
INSERT INTO dim_date(date_id, year, month, month_name, quarter, day, day_of_week, day_name)
SELECT
    d::DATE AS date_id,
    EXTRACT(YEAR FROM d)::INT AS year,
    EXTRACT(MONTH FROM d)::INT AS month,
    TO_CHAR(d, 'Month') AS month_name,
    EXTRACT(QUARTER FROM d)::INT AS quarter,
    EXTRACT(DAY FROM d)::INT AS day,
    EXTRACT(ISODOW FROM d)::INT AS day_of_week,
    TO_CHAR(d, 'Day') AS day_name
FROM generate_series(
    '2021-01-01'::DATE,
    '2025-12-31'::DATE,
    '1 day'
) AS d;

/*
4.Create "dim_metric"
.Objective:--
.Store standardized financial metrics.
.Assign a unique `metric_id` to each metric.
.Categorize metrics into areas such as profitability, capital risk, credit risk, etc. */

CREATE TABLE dim_metric (
    metric_id SERIAL PRIMARY KEY,
    metric_name VARCHAR(100) NOT NULL,
    metric_category VARCHAR(50),
    unit VARCHAR(30)
);

--Insert Financial Metrics
INSERT INTO dim_metric(metric_name, metric_category, unit)
VALUES('Total Net Revenue', 'Income', '$ millions'),
		('Total Noninterest Expense', 'Expense', '$ millions'),
		('Pre-provision Profit', 'Profitability', '$ millions'),
		('Provision for Credit Losses', 'Credit Risk', '$ millions'),
		('Net Income', 'Profitability', '$ millions'),
		('Basic EPS', 'Per Share', '$ per share'),
		('Diluted EPS', 'Per Share', '$ per share'),
		('Book Value Per Share', 'Capital', '$ per share'),
		('Tangible Book Value Per Share', 'Capital', '$ per share'),
		('Cash Dividends Declared Per Share', 'Per Share', '$ per share'),
		('ROE', 'Profitability', '%'),
		('ROTCE', 'Profitability', '%'),
		('Liquidity Coverage Ratio', 'Liquidity Risk', '%'),
		('CET1 Capital Ratio - Standardized', 'Capital Risk', '%'),
		('Tier 1 Capital Ratio - Standardized', 'Capital Risk', '%'),
		('Total Capital Ratio - Standardized', 'Capital Risk', '%'),
		('Loans', 'Balance Sheet', '$ millions'),
		('Total Assets', 'Balance Sheet', '$ millions'),
		('Deposits', 'Balance Sheet', '$ millions'),
		('Common Stockholders'' Equity', 'Balance Sheet', '$ millions'),
		('Total Stockholders'' Equity', 'Balance Sheet', '$ millions'),
		('Closing Share Price', 'Market', '$ per share'),
		('Market Capitalization', 'Market', '$ millions'),
		('Common Shares at Period-End', 'Market', 'millions');
		
/*
5. Create "dim_sector"
.Objective:--
.Store sector and industry classification.
.Initially classify JPMorgan under Financial Services → Diversified Banks. */

CREATE TABLE dim_sector (
    sector_id SERIAL PRIMARY KEY,
    sector_name VARCHAR(100) NOT NULL,
    industry_name VARCHAR(100)
);

--Insert Sector
INSERT INTO dim_sector(sector_name, industry_name)
VALUES('Financial Services', 'Diversified Banks');

--Verify
SELECT * FROM dim_sector;

/*
6. Create "fact_market"
.Objective:---
.Store daily JPM market data.
.Connect market observations to "dim_company" and "dim_date".
.Use (date_id, company_id) as the composite primary key. */

DROP TABLE IF EXISTS fact_market;
CREATE TABLE fact_market (
    date_id DATE NOT NULL,
    company_id VARCHAR(10) NOT NULL,
    ticker VARCHAR(20),
    company_name VARCHAR(100),
    open_price NUMERIC(18,4),
    high_price NUMERIC(18,4),
    low_price NUMERIC(18,4),
    close_price NUMERIC(18,4),
    volume BIGINT,
    daily_range NUMERIC(18,4),
    daily_range_pct NUMERIC(18,6),
    data_quality VARCHAR(30),

    PRIMARY KEY (date_id, company_id),

    FOREIGN KEY (date_id)
        REFERENCES dim_date(date_id),

    FOREIGN KEY (company_id)
        REFERENCES dim_company(company_id)
);

/*
7. Create `fact_market_staging`
.Objective:--
.Create a temporary/staging table for importing the market CSV.
.This avoids problems caused by differences between CSV column order and final table structure.*/

DROP TABLE IF EXISTS fact_market_staging;

CREATE TABLE fact_market_staging (
    date DATE,
    company_id VARCHAR(10),
    open_price NUMERIC,
    high_price NUMERIC,
    low_price NUMERIC,
    close_price NUMERIC,
    volume BIGINT,
    ticker VARCHAR(20),
    company_name VARCHAR(100),
    daily_range NUMERIC,
    daily_range_pct NUMERIC,
    data_quality VARCHAR(30)
);

--Data Import
--Import "fact_market_jpm.csv" into "fact_market_staging" using pgAdmin's **Import/Export Data** option.

/*
8.Load Market Data into `fact_market`
.Objective:--
.Transfer validated data from the staging table into the final market fact table.
*/

INSERT INTO fact_market (date_id,company_id,ticker,company_name,open_price,
high_price,low_price,close_price,volume,daily_range,daily_range_pct,data_quality
)
SELECT date,company_id,ticker,company_name,open_price,high_price,
low_price,close_price,volume,daily_range,daily_range_pct,data_quality
FROM fact_market_staging;

--Verify Staging Data
SELECT date,company_id,ticker,company_name,open_price,high_price,
low_price,close_price,volume,daily_range,daily_range_pct,data_quality
FROM fact_market_staging;

/*
9. Create `fact_financials`
.Objective:---
.Store JPM's annual financial metrics.
.Link financial data to `dim_company`, `dim_metric`, and `dim_date`.*/

CREATE TABLE fact_financials (
    company_id VARCHAR(10) NOT NULL,
    financial_year INT NOT NULL,
    financial_date DATE NOT NULL,
    metric_id INT NOT NULL,
    value NUMERIC(20,4),
    unit VARCHAR(30),

    PRIMARY KEY (company_id, financial_year, metric_id),

    FOREIGN KEY (company_id)
        REFERENCES dim_company(company_id),

    FOREIGN KEY (metric_id)
        REFERENCES dim_metric(metric_id),

    FOREIGN KEY (financial_date)
        REFERENCES dim_date(date_id)
);

/*
10. Create `fact_financials_staging`
.Objective:--
.Temporarily store financial CSV data.
.Keep the original metric name before converting it.*/

CREATE TABLE fact_financials_staging (
    company_id VARCHAR(10),
    financial_year INT,
    financial_date DATE,
    metric VARCHAR(100),
    value NUMERIC,
    unit VARCHAR(30)
);

--Data Import
--Import `fact_financials_jpm.csv` into `fact_financials_staging`.

/*
11. Load Financial Data into `fact_financials`
.Objective:--
.Convert the text metric name into the corresponding `metric_id`.
.Connect the financial data with `dim_metric`. */

INSERT INTO fact_financials (company_id,financial_year,financial_date,
metric_id,value,unit)
SELECT s.company_id,s.financial_year,s.financial_date,m.metric_id,
s.value,s.unit
FROM fact_financials_staging s
JOIN dim_metric m
ON TRIM(s.metric) = TRIM(m.metric_name);

--Verify
SELECT * FROM fact_financials;

--Verify with Metric Names
SELECT f.company_id,f.financial_year,m.metric_name,f.value,f.unit
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
ORDER BY f.financial_year, m.metric_name
LIMIT 20;

/*
12. Create `fact_macro`
.Objective:---
.Store monthly macroeconomic indicators.
.Maintain one observation per month. */

CREATE TABLE fact_macro (
    month DATE PRIMARY KEY,
    avg_treasury_10y NUMERIC(12,6),
    avg_treasury_2y NUMERIC(12,6),
    fed_funds_rate NUMERIC(12,6),
    cpi NUMERIC(15,6),
    unemployment_rate NUMERIC(12,6)
);

/*
13. Create `fact_macro_staging`
.Objective:--
.Import macroeconomic data safely.
.Store macro values as text initially because some source records contain blank values.
.Convert blanks to `NULL` when loading the final table. */

DROP TABLE IF EXISTS fact_macro_staging;

CREATE TABLE fact_macro_staging (
    month DATE,
    avg_treasury_10y TEXT,
    avg_treasury_2y TEXT,
    fed_funds_rate TEXT,
    cpi TEXT,
    unemployment_rate TEXT
);

--Data Import
--Import:fact_macro_monthly.csv into:fact_macro_staging

--14. Check Macro Staging Column Types
SELECT column_name,data_type
FROM information_schema.columns
WHERE table_name = 'fact_macro_staging'
ORDER BY ordinal_position;

/*Expected structure:
month                 date
avg_treasury_10y      text
avg_treasury_2y       text
fed_funds_rate        text
cpi                   text
unemployment_rate     text
*/

--15. Check Macro Staging Data
SELECT month,avg_treasury_10y,avg_treasury_2y,
fed_funds_rate,cpi,unemployment_rate
FROM fact_macro_staging
LIMIT 20;

/*
16. Check Missing Macro Values
.Objective:---
.Identify blank CPI and unemployment observations.
.Preserve missing values as `NULL` instead of treating them as zero. */

SELECT COUNT(*) AS total_rows,COUNT(NULLIF(TRIM(cpi), '')) AS cpi_available,
COUNT(NULLIF(TRIM(unemployment_rate), '')) AS unemployment_available
FROM fact_macro_staging;

/*
17. Load Macro Data into `fact_macro`
.Objective:--
.Convert text values to numeric values.
.Convert blank strings to `NULL`.*/

INSERT INTO fact_macro (month,avg_treasury_10y,avg_treasury_2y,
fed_funds_rate,cpi,unemployment_rate)
SELECT month,NULLIF(avg_treasury_10y, '')::NUMERIC,
NULLIF(avg_treasury_2y, '')::NUMERIC,NULLIF(fed_funds_rate, '')::NUMERIC,
NULLIF(cpi, '')::NUMERIC,NULLIF(unemployment_rate, '')::NUMERIC
FROM fact_macro_staging;

--Important
--If this produces:
--duplicate key value violates unique constraint it means some months have **already been inserted**.In that case, use:

INSERT INTO fact_macro (month,avg_treasury_10y,avg_treasury_2y,
fed_funds_rate,cpi,unemployment_rate)
SELECT s.month,NULLIF(s.avg_treasury_10y, '')::NUMERIC,NULLIF(s.avg_treasury_2y, '')::NUMERIC,
NULLIF(s.fed_funds_rate, '')::NUMERIC,NULLIF(s.cpi, '')::NUMERIC,
NULLIF(s.unemployment_rate, '')::NUMERIC
FROM fact_macro_staging s
WHERE NOT EXISTS (
    SELECT 1
    FROM fact_macro f
    WHERE f.month = s.month
);
-- This inserts only months that aren't already present.

--18. Verify `fact_macro`
--Count
SELECT COUNT(*)
FROM fact_macro;

---  Check data  ---
SELECT *
FROM fact_macro
ORDER BY month
LIMIT 15;

--  Check a particular month ---
SELECT *
FROM fact_macro
WHERE month = '2021-10-01';

/*
19.Final Table Validation
--Objective:--
.check that all dimension and fact tables have been created and populated.*/

SELECT 'dim_company' AS table_name, COUNT(*) AS rows
FROM dim_company

UNION ALL

SELECT 'dim_date', COUNT(*)
FROM dim_date

UNION ALL

SELECT 'dim_metric', COUNT(*)
FROM dim_metric

UNION ALL

SELECT 'dim_sector', COUNT(*)
FROM dim_sector

UNION ALL

SELECT 'fact_market', COUNT(*)
FROM fact_market

UNION ALL

SELECT 'fact_financials', COUNT(*)
FROM fact_financials

UNION ALL

SELECT 'fact_macro', COUNT(*)
FROM fact_macro;

/*
20. Validate Market Relationships
.Objective:--
.Confirm that fact_market correctly connects with `dim_company` and `dim_date`. */

SELECT fm.date_id,dc.company_name,fm.ticker,fm.close_price,fm.volume
FROM fact_market fm
JOIN dim_company dc
ON fm.company_id = dc.company_id
JOIN dim_date dd
ON fm.date_id = dd.date_id
LIMIT 10;

/*
21.Validate Financial Relationships
.Objective:---
.Confirm that `fact_financials` correctly connects to the company and metric dimensions.*/

SELECT f.financial_year,dc.company_name,m.metric_name,f.value,f.unit 
FROM fact_financials f
JOIN dim_company dc
ON f.company_id = dc.company_id
JOIN dim_metric m
ON f.metric_id = m.metric_id
ORDER BY f.financial_year, m.metric_name
LIMIT 20;

--22. Validate Macro Data
SELECT * FROM fact_macro
ORDER BY month
LIMIT 10;

------   for excel:   -----
SELECT
    f.financial_year,
    m.metric_name,
    f.value,
    f.unit
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
ORDER BY f.financial_year, m.metric_name;

---        ****FINAL POSTGRESQL STRUCTURE****      -----   

--After completing all the above steps, the database contains:

----CIB_Risk_Analytics-----
│
├── dim_company
├── dim_date
├── dim_metric
├── dim_sector
│
├── fact_market
├── fact_financials
├── fact_macro
│
├── fact_market_staging
├── fact_financials_staging
└── fact_macro_staging

----Core analytical tables-----
--Dimensions:
• dim_company
• dim_date
• dim_metric
• dim_sector

--Facts:
• fact_market
• fact_financials
• fact_macro 


--Staging tables:
• fact_market_staging
• fact_financials_staging
• fact_macro_staging

--staging tables are used for data loading 
--while the three fact tables are the final analytical tables.


----      **** SQL ANALYSIS ****      ---

select * from fact_market
select * from fact_financials
select * from fact_macro
select * from dim_date
select * from dim_metric
select * from dim_macro

--Q1. Calculate company's daily percentage return using the current day's closing price and the previous trading day's closing price.
select date_id,close_price,((close_price - lag(close_price)over(order by date_id ASc))*100/lag(close_price)over(order by date_id ASc))::numeric(10,2) as previous_price
from fact_market

--Q2. Calculate company's monthly stock return based on the first and last available closing price of each month.
WITH monthly_prices AS (
SELECT d.year,d.month,FIRST_VALUE(f.close_price) OVER ( PARTITION BY d.year, d.month ORDER BY f.date_id ) AS first_close,
FIRST_VALUE(f.close_price) OVER (PARTITION BY d.year, d.monthORDER BY f.date_id DESC) AS last_close
FROM fact_market f
JOIN dim_date d
ON f.date_id = d.date_id
)
SELECT DISTINCT year,month,first_close,last_close,
ROUND(((last_close / first_close) - 1) * 100, 2) AS monthly_return_pct
FROM monthly_prices
ORDER BY year, month;

--Q3. Find the highest and lowest closing price of company and the corresponding trading date.
(
SELECT date_id,close_price,'Highest' AS type FROM fact_market
  WHERE close_price = (SELECT MAX(close_price)FROM fact_market)
)
UNION ALL
(
SELECT date_id,close_price,'Lowest' AS type FROM fact_market
 WHERE close_price = (SELECT MIN(close_price)FROM fact_market)
)
ORDER BY close_price DESC;

--Q4. Find the 10 trading days with the highest trading volume.
select date_id,close_price,volume 
from fact_market
order by volume desc
limit 10;

--Q5. Calculate company's 30-trading-day moving average of closing price.
SELECT date_id, close_price, ROUND(AVG(close_price) OVER (ORDER BY date_id ROWS BETWEEN 29 PRECEDING AND CURRENT ROW),2) AS moving_avg_30d
FROM fact_market
ORDER BY date_id;

--Q6. Calculate company's maximum historical drawdown from its previous highest closing price.
WITH running_peak AS (
SELECT date_id,close_price,MAX(close_price) OVER (ORDER BY date_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS peak_price
FROM fact_market
),
drawdown AS (
SELECT date_id,close_price,peak_price,((close_price / peak_price) - 1) * 100 AS drawdown_pct
FROM running_peak
)
SELECT date_id,close_price,peak_price,ROUND(drawdown_pct, 2) AS drawdown_pct
FROM drawdown
ORDER BY drawdown_pct
LIMIT 1;

--Q7. Show coampny's Net Income for each financial year.
SELECT f.financial_year AS year,f.value AS net_income
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name = 'Net Income'
ORDER BY f.financial_year;

--Q8. Calculate the year-over-year percentage growth in company's Net Income.
WITH net_income AS (
SELECT
f.financial_year AS year,
f.value AS net_income
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name = 'Net Income'
)
SELECT year,net_income,ROUND(((net_income / LAG(net_income) OVER (ORDER BY year)) - 1) * 100,2) AS yoy_growth_pct
FROM net_income
ORDER BY year;

--Q9. Calculate company's year-over-year Total Net Revenue growth.
WITH revenue AS (
SELECT
f.financial_year AS year,
f.value AS revenue
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name = 'Total Net Revenue'
)
SELECT year,revenue,ROUND(((revenue / LAG(revenue) OVER (ORDER BY year)) - 1) * 100,2) AS revenue_growth_pct
FROM revenue
ORDER BY year;

--Q10. For each financial year, show Net Income, ROE, and ROTCE.
SELECT f.financial_year AS year,MAX(CASE WHEN m.metric_name = 'Net Income'THEN f.value END)AS net_income,
MAX(CASE WHEN m.metric_name = 'ROE'THEN f.value END) AS roe,
MAX(CASE WHEN m.metric_name = 'ROTCE'THEN f.value END) AS rotce
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name IN ('Net Income','ROE','ROTCE')
GROUP BY f.financial_year
ORDER BY f.financial_year;

--Q11. Calculate company's year-over-year Total Assets growth percentage.
WITH assets AS (
SELECT f.financial_year AS year,f.value AS total_assets
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name = 'Total Assets'
)
SELECT year,total_assets,
ROUND(((total_assets / LAG(total_assets) OVER (ORDER BY year)) - 1) * 100, 2) AS asset_growth_pct
FROM assets
ORDER BY year;

--Q12. Calculate JPMorgan's Loan-to-Deposit Ratio for each financial year.
SELECT f.financial_year AS year,
MAX(CASE WHEN m.metric_name = 'Loans' THEN f.value END) AS loans,
MAX(CASE WHEN m.metric_name = 'Deposits' THEN f.value END) AS deposits,
ROUND(MAX(CASE WHEN m.metric_name = 'Loans' THEN f.value END)/
NULLIF(MAX(CASE WHEN m.metric_name = 'Deposits' THEN f.value END), 0) * 100,2) AS loan_to_deposit_ratio
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name IN ('Loans', 'Deposits')
GROUP BY f.financial_year
ORDER BY f.financial_year;

--Q13. For each financial year, show CET1 Capital Ratio, Tier 1 Capital Ratio, and Total Capital Ratio.
SELECT f.financial_year AS year,
MAX(CASE WHEN m.metric_name = 'CET1 Capital Ratio - Standardized' THEN f.value END) AS cet1,
MAX(CASE WHEN m.metric_name = 'Tier 1 Capital Ratio - Standardized' THEN f.value END) AS tier1,
MAX(CASE WHEN m.metric_name = 'Total Capital Ratio - Standardized' THEN f.value END) AS total_capital
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name IN (
'CET1 Capital Ratio - Standardized',
'Tier 1 Capital Ratio - Standardized',
'Total Capital Ratio - Standardized'
)
GROUP BY f.financial_year
ORDER BY f.financial_year;

--Q14. Show company's Liquidity Coverage Ratio for each financial year and identify the year with the lowest LCR.
SELECT f.financial_year AS year,f.value AS lcr
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name = 'Liquidity Coverage Ratio'
ORDER BY f.financial_year;

--Q15. For each financial year, calculate Provision for Credit Losses as a percentage of Loans.
SELECT f.financial_year AS year,
MAX(CASE WHEN m.metric_name = 'Provision for Credit Losses' THEN f.value END) AS provision_for_credit_losses,
MAX(CASE WHEN m.metric_name = 'Loans' THEN f.value END) AS loans,
ROUND(MAX(CASE WHEN m.metric_name = 'Provision for Credit Losses' THEN f.value END)
/NULLIF(MAX(CASE WHEN m.metric_name = 'Loans' THEN f.value END), 0) * 100,2) AS credit_loss_ratio
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
WHERE m.metric_name IN ('Provision for Credit Losses', 'Loans')
GROUP BY f.financial_year
ORDER BY f.financial_year;

--Q16. Combine company's monthly stock return with the monthly average 10-Year Treasury yield.
WITH monthly_prices AS (
SELECT d.year,d.month,FIRST_VALUE(f.close_price) OVER (PARTITION BY d.year, d.month ORDER BY f.date_id) AS first_close,
FIRST_VALUE(f.close_price) OVER (PARTITION BY d.year, d.month ORDER BY f.date_id DESC) AS last_close
FROM fact_market f
JOIN dim_date d
ON f.date_id = d.date_id
),
monthly_returns AS (
SELECT DISTINCT year,month,((last_close / first_close) - 1) * 100 AS jpm_monthly_return
FROM monthly_prices
)
SELECT MAKE_DATE(r.year, r.month, 1) AS month,ROUND(r.jpm_monthly_return, 2) AS jpm_monthly_return,m.avg_treasury_10y AS treasury_10y
FROM monthly_returns r
JOIN fact_macro m
ON m.month = MAKE_DATE(r.year, r.month, 1)
ORDER BY month;

--Q17. Compare company's average monthly return during high Federal Funds Rate periods versus low Federal Funds Rate periods.
WITH monthly_prices AS (
SELECT d.year,d.month,FIRST_VALUE(f.close_price) OVER (PARTITION BY d.year, d.month ORDER BY f.date_id) AS first_close,
FIRST_VALUE(f.close_price) OVER (PARTITION BY d.year, d.month ORDER BY f.date_id DESC) AS last_close
FROM fact_market f
JOIN dim_date d
ON f.date_id = d.date_id
),
monthly_returns AS (SELECT DISTINCT MAKE_DATE(year, month, 1) AS month,
((last_close / first_close) - 1) * 100 AS jpm_return
FROM monthly_prices
),
rate_environment AS (SELECT month,fed_funds_rate,
CASE
WHEN fed_funds_rate > (SELECT AVG(fed_funds_rate) FROM fact_macro)
THEN 'High Rate'
ELSE 'Low Rate'
END AS rate_environment
FROM fact_macro
)
SELECT r.rate_environment,ROUND(AVG(m.jpm_return), 2) AS avg_jpm_return
FROM rate_environment r
JOIN monthly_returns m
ON r.month = m.month
GROUP BY r.rate_environment
ORDER BY r.rate_environment;

--Q18. Create a yearly CIB and Risk Summary containing Revenue, Net Income, Net Income Growth, ROE, ROTCE, CET1, Loans, Deposits, Total Assets, Asset Growth, Loan-to-Deposit Ratio, LCR, Provision for Credit Losses, and Credit Loss Ratio.
WITH yearly_metrics AS (
SELECT f.financial_year AS year,
MAX(CASE WHEN m.metric_name = 'Total Net Revenue' THEN f.value END) AS revenue,
MAX(CASE WHEN m.metric_name = 'Net Income' THEN f.value END) AS net_income,
MAX(CASE WHEN m.metric_name = 'ROE' THEN f.value END) AS roe,
MAX(CASE WHEN m.metric_name = 'ROTCE' THEN f.value END) AS rotce,
MAX(CASE WHEN m.metric_name = 'CET1 Capital Ratio - Standardized' THEN f.value END) AS cet1,
MAX(CASE WHEN m.metric_name = 'Loans' THEN f.value END) AS loans,
MAX(CASE WHEN m.metric_name = 'Deposits' THEN f.value END) AS deposits,
MAX(CASE WHEN m.metric_name = 'Total Assets' THEN f.value END) AS total_assets,
MAX(CASE WHEN m.metric_name = 'Liquidity Coverage Ratio' THEN f.value END) AS lcr,
MAX(CASE WHEN m.metric_name = 'Provision for Credit Losses' THEN f.value END) AS provision_for_credit_losses
FROM fact_financials f
JOIN dim_metric m
ON f.metric_id = m.metric_id
GROUP BY f.financial_year
),
final_analysis AS (SELECT *,LAG(net_income) OVER (ORDER BY year) AS previous_net_income,
LAG(total_assets) OVER (ORDER BY year) AS previous_assets
FROM yearly_metrics
)
SELECT year,revenue,net_income,ROUND(((net_income / NULLIF(previous_net_income, 0)) - 1) * 100, 2) AS net_income_growth,
roe,rotce,cet1,loans,deposits,total_assets,ROUND(((total_assets / NULLIF(previous_assets, 0)) - 1) * 100, 2) AS asset_growth,
ROUND(loans / NULLIF(deposits, 0) * 100, 2) AS loan_to_deposit,
lcr,provision_for_credit_losses,ROUND(provision_for_credit_losses / NULLIF(loans, 0) * 100, 2) AS credit_loss_ratio
FROM final_analysis
ORDER BY year;

SELECT current_database();
