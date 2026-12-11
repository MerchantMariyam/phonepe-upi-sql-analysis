# PhonePe UPI Transactions Analysis (SQL)

How has UPI grown in India, where is it used the most, and what is it used for? I built a MySQL database from PhonePe Pulse data and answered 42 business questions with SQL.

## Dataset
- [PhonePe Pulse](https://github.com/PhonePe/pulse), PhonePe's public data on UPI transactions, users and merchants
- 2018 Q1 to 2026 Q2, 36 states and UTs, 783 districts
- 5 tables:
  - `states`: region and type (State or UT) for each state
  - `agg_transaction`: state-level transactions by payment category
  - `map_transaction`: district-level transaction count and amount (26,616 rows)
  - `map_user`: district-level registered users (26,622 rows)
  - `map_merchant`: district-level registered merchants (24,737 rows)

## Database design
- Primary keys on state + year + quarter (+ category or district)
- Every table links to `states` through a foreign key on `state`

## Data checks
- No duplicates, no missing quarters from 2018 to 2025, and no NULL or zero values in transaction counts and amounts.
- Bilaspur, Hamirpur and Pratapgarh exist in two states each, so districts are always grouped together with their state.
- Merchant data is incomplete before 2023 (1,885 district-quarters have users but no merchants), so merchant analysis uses 2023 onwards.

## Key findings
- **Growth is huge but slowing:** transactions grew from about 111 crore in 2018 to 12,854 crore in 2025, but yearly growth fell from 130% in 2021 to 29% in 2025.
- **Shops overtook friends:** P2P and merchant (Retail) payments were almost equal until 2021. By 2025, merchant payments (about 7,962 crore) were nearly double P2P (about 4,115 crore).
- **A few states dominate:** Maharashtra, Karnataka and Telangana made up about 35% of transactions in 2025, and the top 5 states more than half.
- **Value is concentrated in cities:** the top 25% of districts held 71.2% of transaction value, the bottom 25% only 1.4%. Bengaluru Urban was the top district in every quarter of 2025 (about 7.92 lakh crore for the year).
- **More users does not mean more use:** Telangana had the most transactions per user in 2025 Q4 (about 100), while Maharashtra, the biggest state by total, was only 5th.
- **The North-East is catching up fastest:** Assam grew 101.7% a year from 2021 to 2025, and Manipur's transactions per user tripled from 2023 to 2025.

## SQL concepts used
Joins (INNER, LEFT, self-join), GROUP BY / HAVING, CASE WHEN, subqueries, CTEs, window functions (RANK, DENSE_RANK, ROW_NUMBER, NTILE, LAG, running totals, moving averages), CAGR with POWER, views, primary and foreign keys

## How to run
1. Download the data from the PhonePe Pulse repository and convert it to CSV files.
2. Run `01_create_tables.sql` to create the database and tables, load the CSV files, then add the keys.
3. Run the queries in `02_analysis.sql`.

## Files
- `01_create_tables.sql`: database, tables, data loading and keys
- `02_analysis.sql`: 42 questions with their queries and insights

## Tools
MySQL, MySQL Workbench
