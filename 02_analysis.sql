-- PhonePe Pulse UPI Analysis: analysis queries
-- Author: Mariyam Merchant
-- Run 01_create_tables.sql first.
-- Amounts are in rupees. 1 crore = 10,000,000 and 1 lakh crore = 1,000,000,000,000.
-- 2026 has only Q1 and Q2, so it is left out of full-year comparisons.

use phonepe_pulse;

-- ===================== DATA CHECKS =====================

-- Q1. Does map_transaction have any duplicate rows for the same state, year, quarter and district?
SELECT state, year, quarter, district, COUNT(*) AS times_found
FROM map_transaction
GROUP BY state, year, quarter, district
HAVING COUNT(*) > 1;
-- No duplicates. The primary key on (state, year, quarter, district) makes sure of this.

-- Q2. Are any quarters or years missing for any state? (2026 is left out because it has only 2 quarters.)
SELECT state, year, COUNT(DISTINCT quarter) AS quarters_found
FROM agg_transaction
WHERE year < 2026
GROUP BY state, year
HAVING COUNT(DISTINCT quarter) < 4;

SELECT state, COUNT(DISTINCT year) AS years_found
FROM agg_transaction
GROUP BY state
HAVING COUNT(DISTINCT year) < 9;
-- Both queries return no rows: every state and UT has all 4 quarters from 2018 to 2025 and all 9 years, so there are no gaps.

-- Q3. Are there rows in map_transaction where the count or amount is NULL or zero?
SELECT *
FROM map_transaction
WHERE txn_count IS NULL
   OR txn_amount IS NULL
   OR txn_count = 0
   OR txn_amount = 0;
-- No such rows, so no cleaning is needed for these two columns.

-- Q4. How many distinct states and districts are in map_transaction?
select count(distinct state) as dist_state, count(distinct district) as dist_district
from map_transaction;

SELECT COUNT(DISTINCT state, district) AS dist_district
FROM map_transaction;

SELECT district, COUNT(DISTINCT state) AS states_count
FROM map_transaction
GROUP BY district
HAVING COUNT(DISTINCT state) > 1;

SELECT DISTINCT district, state
FROM map_transaction
WHERE district IN ('bilaspur district', 'hamirpur district', 'pratapgarh district')
ORDER BY district;
-- The data covers 36 states/UTs and 783 districts.
-- Counting district names alone gives 780, because Bilaspur, Hamirpur and Pratapgarh exist in two states each.
-- So I always group districts together with their state.

-- Q5. Which districts in Maharashtra have "pune" or "mumbai" in their name?
SELECT DISTINCT district
FROM map_transaction
WHERE state = 'maharashtra'
  AND (district LIKE '%pune%' OR district LIKE '%mumbai%');
-- 3 districts: Pune, Mumbai and Mumbai Suburban. Mumbai is split in two, so a city-level number for Mumbai needs both added together.

-- Q6. How many district-quarters have user data but no merchant data, by year?
SELECT a.year, COUNT(*) AS missing_rows
FROM map_user AS a
LEFT JOIN map_merchant AS b
  ON a.state = b.state
 AND a.year = b.year
 AND a.quarter = b.quarter
 AND a.district = b.district
WHERE b.district IS NULL
GROUP BY a.year
ORDER BY a.year;
-- 1,885 district-quarters have users but no merchants, almost all in the early years (1,736 in 2018, 6 in 2022, 0 from 2023).
-- So I use only 2023 onwards for anything based on merchants.

-- ===================== INDIA'S GROWTH =====================

-- Q7. Total transactions in India for each year.
select year, sum(txn_count) as total_txns 
from agg_transaction
group by year
order by year;

SELECT DISTINCT quarter
FROM agg_transaction
WHERE year = 2026;
-- Transactions went up every year from 2018 to 2025.
-- 2026 looks lower only because it has 2 quarters so far (Q1 and Q2), not because of a real fall.

-- Q8. Year-on-year growth % of India's transactions (2018 to 2025).
WITH yearly AS (
    SELECT year, SUM(txn_count) AS total
    FROM agg_transaction
    WHERE year < 2026
    GROUP BY year
)
SELECT year,
       ROUND(total / 10000000, 0) AS total_crore,
       ROUND(LAG(total) OVER (ORDER BY year) / 10000000, 0) AS prev_year_crore,
       ROUND((total - LAG(total) OVER (ORDER BY year)) * 100 / LAG(total) OVER (ORDER BY year), 1) AS yoy_growth_pct
FROM yearly
ORDER BY year;
-- Transactions grew from about 111 crore in 2018 to about 12,854 crore in 2025.
-- But growth is slowing: 130.0% in 2021, 109.4% in 2022, 66.4% in 2023, 54.5% in 2024 and 29.4% in 2025.
-- 2018 has no growth value because there is no earlier year to compare with.

-- Q9. Running total of India's transactions, quarter by quarter.
WITH quarterly AS (
    SELECT year, quarter, SUM(txn_count) AS total
    FROM agg_transaction
    GROUP BY year, quarter
)
SELECT year, quarter,
       ROUND(total / 10000000, 0) AS quarter_crore,
       ROUND(SUM(total) OVER (ORDER BY year, quarter) / 10000000, 0) AS running_total_crore
FROM quarterly
ORDER BY year, quarter;
-- By 2026 Q2 the running total reached about 43,744 crore transactions.
-- 2025 alone (about 12,854 crore) was about 35% of everything up to the end of 2025.
-- The quarterly total fell only once, in 2020 Q2 (about 146 crore vs 163 crore in Q1), the COVID lockdown quarter.

-- Q10. 4-quarter moving average of India's transactions.
WITH quarterly AS (
    SELECT year, quarter, SUM(txn_count) AS total
    FROM agg_transaction
    GROUP BY year, quarter
)
SELECT year, quarter,
       ROUND(total / 10000000, 0) AS quarter_crore,
       ROUND(AVG(total) OVER (ORDER BY year, quarter
                              ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) / 10000000, 0) AS moving_avg_4q_crore
FROM quarterly
ORDER BY year, quarter;
-- Quarterly transactions went from 14 crore in 2018 Q1 to 3,866 crore in 2026 Q2, the highest quarter so far.
-- The 4-quarter moving average (3,570 crore in 2026 Q2) rises every quarter, and each quarter sits above its moving average, so growth has not stopped.
-- The first 3 quarters of 2018 average fewer than 4 quarters, because there is no earlier data.

-- Q11. Is there a seasonal pattern? Average quarter-on-quarter growth for each quarter (2022 to 2025).
WITH quarterly AS (
    SELECT year, quarter, SUM(txn_count) AS total
    FROM agg_transaction
    GROUP BY year, quarter
),
growth AS (
    SELECT year, quarter,
           (total - LAG(total) OVER (ORDER BY year, quarter)) * 100
             / LAG(total) OVER (ORDER BY year, quarter) AS qoq_pct
    FROM quarterly
)
SELECT quarter,
       ROUND(AVG(qoq_pct), 1) AS avg_qoq_growth_pct,
       COUNT(qoq_pct) AS quarters_counted
FROM growth
WHERE year BETWEEN 2022 AND 2025
GROUP BY quarter
ORDER BY quarter;
-- From 2022 to 2025, growth was strongest in Q1 (14.2% on average over the previous quarter) and Q2 (13.7%),
-- and weakest in Q4 (9.5%), with Q3 in between (11.0%).
-- So UPI growth is not equal through the year: the first half of the year grows faster than the second half.

-- ===================== PAYMENT CATEGORIES =====================

-- Q12. Total transactions by category (P2P, Retail, etc.) across all years.
select category, sum(txn_count) as total_txns
from agg_transaction
group by category
order by total_txns desc;
-- Retail (paying shops and merchants) is the biggest category with about 59% of all transactions, ahead of P2P (sending money to people) at about 34% and Utility bills at about 7%.
-- So UPI is used more for buying things than for sending money to friends.

-- Q13. P2P and Retail transactions side by side for each year (in crore).
SELECT year,
       round(SUM(CASE WHEN category = 'P2P' THEN txn_count ELSE 0 END) / 10000000, 0) AS p2p_txns,
       round(SUM(CASE WHEN category = 'Retail' THEN txn_count ELSE 0 END) / 10000000, 0) AS retail_txns
FROM agg_transaction
GROUP BY year
ORDER BY year;
-- From 2018 to 2021, P2P and Retail were almost equal every year (2021: about 777 crore P2P vs 795 crore Retail).
-- From 2022 Retail pulled ahead, and by 2025 it was nearly double P2P (about 7,962 crore vs 4,115 crore).
-- UPI has shifted from mostly sending money to people to mostly paying merchants.

-- Q14. Retail and P2P share of each state's transactions in 2025.
SELECT state,
       ROUND(SUM(CASE WHEN category = 'Retail' THEN txn_count ELSE 0 END) * 100 / SUM(txn_count), 1) AS retail_share_pct,
       ROUND(SUM(CASE WHEN category = 'P2P' THEN txn_count ELSE 0 END) * 100 / SUM(txn_count), 1) AS p2p_share_pct
FROM agg_transaction
WHERE year = 2025
GROUP BY state
ORDER BY retail_share_pct DESC;
-- Retail's share is highest in UTs and city-states: Chandigarh (69.8%), Lakshadweep and Dadra & Nagar Haveli and Daman & Diu (68.3% each), Puducherry (67.0%) and Delhi (66.5%).
-- It is lowest in the North-East: Meghalaya (50.1%), Nagaland (49.1%), Mizoram (48.8%) and Manipur (41.3%).
-- Manipur is the only state or UT where P2P (49.2%) is higher than Retail, so people there still use UPI more to send money than to pay shops.

-- ===================== STATES AND REGIONS =====================

-- Q15. Top 10 states by total transactions in 2025.
select state, sum(txn_count) as total_txns 
from agg_transaction 
where year = 2025
group by state
order by total_txns desc
limit 10;
-- Maharashtra led India in 2025 with about 16.9 billion transactions, followed by Karnataka and Telangana. Uttar Pradesh was 4th.

-- Q16. Each state's share (%) of India's transactions in 2025.
WITH state_totals AS (
    SELECT state, SUM(txn_count) AS total
    FROM agg_transaction
    WHERE year = 2025
    GROUP BY state
)
SELECT state,
       total,
       ROUND(total * 100 / (SELECT SUM(total) FROM state_totals), 2) AS pct_share
FROM state_totals
ORDER BY pct_share DESC;
-- Maharashtra had the biggest share (13.12%), followed by Karnataka (11.96%) and Telangana (9.89%).
-- Just these 3 of 36 states and UTs made up about 35% of India's UPI transactions.

-- Q17. Pareto check: how many states make up 80% of India's transactions in 2025?
WITH state_totals AS (
    SELECT state, SUM(txn_count) AS total
    FROM agg_transaction
    WHERE year = 2025
    GROUP BY state
),
cumulative AS (
    SELECT state, total,
           ROW_NUMBER() OVER (ORDER BY total DESC) AS state_rank,
           SUM(total) OVER (ORDER BY total DESC ROWS UNBOUNDED PRECEDING) * 100
             / SUM(total) OVER () AS cumulative_pct
    FROM state_totals
)
SELECT state_rank, state,
       ROUND(total / 10000000, 0) AS total_crore,
       ROUND(cumulative_pct, 1) AS cumulative_share_pct
FROM cumulative
ORDER BY state_rank;
-- Just 5 of 36 states and UTs make up more than half (52.3%) of India's transactions: Maharashtra, Karnataka, Telangana, Uttar Pradesh and Andhra Pradesh.
-- At the other end, Ladakh, Andaman & Nicobar, Mizoram and Lakshadweep each have under 5 crore transactions, so UPI activity is highly concentrated.

-- Q18. Which states crossed 1 billion transactions in 2025?
SELECT state, SUM(txn_count) AS total_txn
FROM agg_transaction
WHERE year = 2025
GROUP BY state
HAVING total_txn > 1000000000
ORDER BY total_txn DESC;
-- 18 of 36 states and UTs crossed 1 billion transactions in 2025, led by Maharashtra (about 16.9 billion). Kerala only just made it at about 1.03 billion.

-- Q19. Which states were above the average state total in 2025?
SELECT state,
       ROUND(SUM(txn_count) / 10000000, 0) AS total_crore
FROM agg_transaction
WHERE year = 2025
GROUP BY state
HAVING SUM(txn_count) > (
    SELECT SUM(txn_count) / COUNT(DISTINCT state)
    FROM agg_transaction
    WHERE year = 2025
)
ORDER BY total_crore DESC;
-- The average state had about 357 crore transactions, and only 14 of 36 were above it (Maharashtra at about 1,686 crore down to Tamil Nadu at about 369 crore).
-- The other 22 were below average, because a few very big states pull the average up.

-- Q20. Which state had the second-highest transactions in 2025? (two methods)
-- Method 1: LIMIT with OFFSET
select state, sum(txn_count) as Total_count
from map_transaction
where year = 2025
group by state
order by Total_count desc
limit 1
offset 1;

-- Method 2: subquery (the highest total that is below the maximum)
SELECT state, SUM(txn_count) AS total_count
FROM map_transaction
WHERE year = 2025
GROUP BY state
HAVING SUM(txn_count) = (
    SELECT MAX(state_total)
    FROM (
        SELECT SUM(txn_count) AS state_total
        FROM map_transaction
        WHERE year = 2025
        GROUP BY state
    ) AS t
    WHERE state_total < (
        SELECT MAX(state_total2)
        FROM (
            SELECT SUM(txn_count) AS state_total2
            FROM map_transaction
            WHERE year = 2025
            GROUP BY state
        ) AS t2
    )
);
-- Karnataka was second with about 1,538 crore (15.4 billion) transactions, behind Maharashtra (about 1,686 crore, Q15).
-- Both methods give the same answer.

-- Q21. Rank states by 2025 transactions with RANK, DENSE_RANK and ROW_NUMBER.
with state_totals AS (
    SELECT state, SUM(txn_count) AS total
    FROM agg_transaction
    WHERE year = 2025
    GROUP BY state
)
SELECT state,
       ROUND(total / 10000000, 0) AS total_crore,
       RANK()       OVER (ORDER BY total DESC) AS rnk,
       DENSE_RANK() OVER (ORDER BY total DESC) AS dense_rnk,
       ROW_NUMBER() OVER (ORDER BY total DESC) AS row_num
FROM state_totals
ORDER BY total DESC;
-- Maharashtra is 1st, Karnataka 2nd and Telangana 3rd. No two states have the same total, so all three functions give the same numbers here.
-- They only differ when there is a tie: RANK skips a number (1, 1, 3), DENSE_RANK does not (1, 1, 2), and ROW_NUMBER never repeats (1, 2, 3).

-- Q21b. Second-highest state using DENSE_RANK.
WITH state_totals AS (
    SELECT state, SUM(txn_count) AS total
    FROM agg_transaction
    WHERE year = 2025
    GROUP BY state
),
ranked AS (
    SELECT state, total, DENSE_RANK() OVER (ORDER BY total DESC) AS dense_rnk
    FROM state_totals
)
SELECT state, total
FROM ranked
WHERE dense_rnk = 2;
-- Karnataka again. This method is safer than OFFSET, because if two states tied for 2nd place, DENSE_RANK would return both.

-- Q22. Which states grew fastest from 2021 to 2025? (compound annual growth rate, CAGR)
WITH totals AS (
    SELECT state,
           SUM(CASE WHEN year = 2021 THEN txn_count END) AS txns_2021,
           SUM(CASE WHEN year = 2025 THEN txn_count END) AS txns_2025
    FROM agg_transaction
    WHERE year IN (2021, 2025)
    GROUP BY state
)
SELECT state,
       ROUND(txns_2021 / 10000000, 1) AS crore_2021,
       ROUND(txns_2025 / 10000000, 1) AS crore_2025,
       ROUND((POWER(txns_2025 / txns_2021, 0.25) - 1) * 100, 1) AS cagr_pct
FROM totals
ORDER BY cagr_pct DESC;
-- From 2021 to 2025, the fastest growth was in smaller states: Assam (101.7% a year, from 10.4 to 171.7 crore), Arunachal Pradesh and Meghalaya (95.8% each) and Jammu & Kashmir (95.2%).
-- Lakshadweep (92.5%) is also near the top, but only because it started from almost zero.
-- The slowest were Kerala (44.7%), Puducherry (46.1%) and Chandigarh (50.8%), but even they grew about 4 times in 4 years.

-- Q23. Which states climbed or fell the most in the ranking between 2021 and 2025?
WITH totals AS (
    SELECT state, year, SUM(txn_count) AS total
    FROM agg_transaction
    WHERE year IN (2021, 2025)
    GROUP BY state, year
),
ranked AS (
    SELECT state, year, RANK() OVER (PARTITION BY year ORDER BY total DESC) AS rnk
    FROM totals
)
SELECT a.state,
       a.rnk AS rank_2021,
       b.rnk AS rank_2025,
      CAST(a.rnk AS SIGNED) - CAST(b.rnk AS SIGNED) AS PLACES_GAINED
FROM ranked AS a
JOIN ranked AS b
  ON a.state = b.state
 AND a.year = 2021
 AND b.year = 2025
ORDER BY places_gained DESC;
-- Arunachal Pradesh climbed the most (28th to 24th), followed by Assam (20th to 17th). Uttar Pradesh moved up from 6th to 4th, and West Bengal and Gujarat gained 2 places each.
-- Tamil Nadu fell the most, from 8th to 14th, while Puducherry dropped 4 places and Manipur 3.
-- So the North-East and big northern states are gaining ground, while some southern states are growing more slowly than the rest.

-- Q24. Since 2022, how many quarters did each state's transactions fall compared with the previous quarter?
WITH quarterly AS (
    SELECT state, year, quarter, SUM(txn_count) AS total
    FROM agg_transaction
    GROUP BY state, year, quarter
),
changes AS (
    SELECT state, year, quarter,
           total - LAG(total) OVER (PARTITION BY state ORDER BY year, quarter) AS change_from_prev
    FROM quarterly
)
SELECT state,
       SUM(change_from_prev < 0) AS quarters_with_a_fall
FROM changes
WHERE year >= 2022
GROUP BY state
ORDER BY quarters_with_a_fall DESC, state;
-- Insight: [run and send result]

-- Q25. Quarter-on-quarter growth % of transactions in Delhi.
WITH delhi_q AS (
    SELECT year, quarter, SUM(txn_count) AS total
    FROM agg_transaction
    WHERE state = 'delhi'
    GROUP BY year, quarter
)
SELECT year, quarter,
       ROUND(total / 10000000, 1) AS total_crore,
       ROUND((total - LAG(total) OVER (ORDER BY year, quarter)) * 100
             / LAG(total) OVER (ORDER BY year, quarter), 1) AS qoq_growth_pct
FROM delhi_q
ORDER BY year, quarter;
-- Delhi went from about 0.5 crore transactions in 2018 Q1 to about 117.2 crore in 2026 Q2.
-- The only clear fall was in 2020 Q2 (-19.2%, the lockdown quarter), and 2026 Q1 was flat (0.0%).
-- Quarterly growth has slowed from 40-98% in 2018 to under 10% in most quarters since 2024.

-- Q26. Total transactions by region in 2025.
select b.region, round(sum(a.txn_count) / 10000000, 0) as total_count_crore
from agg_transaction as a 
join states as b
on a.state = b.state
where a.year = 2025
group by b.region
order by total_count_crore desc;
-- The South led with about 4,343 crore transactions, followed by the North (about 3,120 crore). West (about 2,109 crore) and East (about 2,084 crore) were almost equal.
-- The North-East was lowest at about 214 crore, about 20 times less than the South.

-- Q27. Top state in each region in 2025.
WITH state_totals AS (
    SELECT b.region, a.state, SUM(a.txn_count) AS total
    FROM agg_transaction AS a
    JOIN states AS b ON a.state = b.state
    WHERE a.year = 2025
    GROUP BY b.region, a.state
),
ranked AS (
    SELECT region, state, total,
           RANK() OVER (PARTITION BY region ORDER BY total DESC) AS rnk
    FROM state_totals
)
SELECT region, state, ROUND(total / 10000000, 0) AS total_crore
FROM ranked
WHERE rnk = 1
ORDER BY total DESC;
-- The leaders were Maharashtra (West, about 1,686 crore), Karnataka (South, about 1,538 crore), Uttar Pradesh (North, about 1,169 crore),
-- Madhya Pradesh (Central, about 764 crore), Bihar (East, about 715 crore) and Assam (North-East, about 172 crore).

-- Q28. States vs Union Territories: total transaction amount in 2025 (lakh crore).
select a.state_type, round(sum(b.txn_amount) / 1000000000000, 1) as total_amount_lakh_cr
from states as a 
join map_transaction as b 
on a.state = b.state
where b.year = 2025
group by a.state_type
order by total_amount_lakh_cr desc;
-- States made up about 149.9 lakh crore and UTs about 5.5 lakh crore, so UTs were only about 3.5% of the total value.

-- Q29. Label each state High, Medium or Low by its 2025 transaction amount
-- (High: above 10 lakh crore, Medium: 2 to 10 lakh crore, Low: below 2 lakh crore).
SELECT state,
       ROUND(SUM(txn_amount) / 1000000000000, 2) AS total_lakh_crore,
       CASE
           WHEN SUM(txn_amount) > 10000000000000 THEN 'High'
           WHEN SUM(txn_amount) >= 2000000000000 THEN 'Medium'
           ELSE 'Low'
       END AS amount_category
FROM map_transaction
WHERE year = 2025
GROUP BY state
ORDER BY SUM(txn_amount) DESC;

-- How many states are in each group
WITH labelled AS (
    SELECT state,
           CASE
               WHEN SUM(txn_amount) > 10000000000000 THEN 'High'
               WHEN SUM(txn_amount) >= 2000000000000 THEN 'Medium'
               ELSE 'Low'
           END AS amount_category
    FROM map_transaction
    WHERE year = 2025
    GROUP BY state
)
SELECT amount_category, COUNT(*) AS states
FROM labelled
GROUP BY amount_category;
-- Only 6 states were High: Maharashtra, Karnataka, Telangana, Andhra Pradesh, Uttar Pradesh and Rajasthan.
-- 10 were Medium and 20 were Low, so most of India's UPI value comes from a small group of states.

-- ===================== DISTRICTS =====================

-- Q30. Top 5 districts by transaction amount in 2025 Q4.
select district, state, sum(txn_amount) as total_txnamt
from map_transaction
where year = 2025 and quarter = 4
group by district, state
order by total_txnamt desc
limit 5;
-- Bengaluru Urban led with about 2.04 lakh crore, more than double the next district, Pune (about 0.98 lakh crore).
-- Telangana had 2 districts in the top 5 (Rangareddy and Medchal Malkajgiri).

-- Q31. Which district had the highest transaction amount in the whole of 2025?
SELECT state, district, ROUND(SUM(txn_amount) / 10000000, 0) AS total_crore
FROM map_transaction
WHERE year = 2025
GROUP BY state, district
HAVING SUM(txn_amount) = (
    SELECT MAX(district_total)
    FROM (
        SELECT SUM(txn_amount) AS district_total
        FROM map_transaction
        WHERE year = 2025
        GROUP BY state, district
    ) AS t
);
-- Bengaluru Urban (Karnataka), with about 7.92 lakh crore. It was also the top district in Q4 (Q30).

-- Q32. Top 3 districts in each state by transaction amount in 2025.
WITH district_totals AS (
    SELECT state, district, SUM(txn_amount) AS total_amount
    FROM map_transaction
    WHERE year = 2025
    GROUP BY state, district
),
ranked AS (
    SELECT state, district, total_amount,
           ROW_NUMBER() OVER (PARTITION BY state ORDER BY total_amount DESC) AS rn
    FROM district_totals
)
SELECT state, district, ROUND(total_amount / 10000000, 0) AS amount_crore, rn
FROM ranked
WHERE rn <= 3
ORDER BY state, rn;
-- The top district in each state is usually its main city: Bengaluru Urban (Karnataka), Pune (Maharashtra), Rangareddy (Telangana) and Jaipur (Rajasthan).
-- In Uttar Pradesh it is Gautam Buddha Nagar (Noida), at about 1,15,234 crore.
-- Chandigarh and Lakshadweep have only 1 district, and Goa and Ladakh 2, so they show fewer than 3 rows.

-- Q32b. Was Bengaluru Urban the top district in every quarter of 2025?
WITH dq AS (
    SELECT quarter, state, district, SUM(txn_amount) AS amt
    FROM map_transaction
    WHERE year = 2025
    GROUP BY quarter, state, district
),
r AS (
    SELECT quarter, state, district, amt,
           RANK() OVER (PARTITION BY quarter ORDER BY amt DESC) AS rnk
    FROM dq
)
SELECT quarter, state, district, ROUND(amt / 10000000, 0) AS amount_crore
FROM r
WHERE rnk = 1
ORDER BY quarter;
-- Yes. Bengaluru Urban was first in all 4 quarters, with about 1.93 to 2.04 lakh crore each quarter.

-- Q33. How concentrated is UPI value? Share of the top 10 and top 50 districts in 2025.
WITH district_totals AS (
    SELECT state, district, SUM(txn_amount) AS amt
    FROM map_transaction
    WHERE year = 2025
    GROUP BY state, district
),
ranked AS (
    SELECT amt, ROW_NUMBER() OVER (ORDER BY amt DESC) AS rn
    FROM district_totals
)
SELECT COUNT(*) AS total_districts,
       ROUND(SUM(CASE WHEN rn <= 10 THEN amt ELSE 0 END) * 100 / SUM(amt), 1) AS top_10_share_pct,
       ROUND(SUM(CASE WHEN rn <= 50 THEN amt ELSE 0 END) * 100 / SUM(amt), 1) AS top_50_share_pct
FROM ranked;
-- Out of 783 districts, the top 10 made up 18.1% of India's transaction value in 2025, and the top 50 made up 38.4%.
-- So about 6% of districts handle almost 40% of all UPI value.

-- Q34. Split districts into 4 equal groups (quartiles) by 2025 amount. How much value does each group have?
WITH district_totals AS (
    SELECT state, district, SUM(txn_amount) AS amt
    FROM map_transaction
    WHERE year = 2025
    GROUP BY state, district
),
quartiles AS (
    SELECT amt, NTILE(4) OVER (ORDER BY amt DESC) AS quartile
    FROM district_totals
)
SELECT quartile,
       COUNT(*) AS districts,
       ROUND(SUM(amt) / 1000000000000, 2) AS amount_lakh_crore,
       ROUND(SUM(amt) * 100 / (SELECT SUM(amt) FROM district_totals), 1) AS share_pct
FROM quartiles
GROUP BY quartile
ORDER BY quartile;
-- The top quarter of districts (196) handled 71.2% of all transaction value in 2025 (about 110.6 lakh crore).
-- The bottom quarter (195 districts) handled only 1.4% (about 2.2 lakh crore), about 50 times less.
-- UPI value is concentrated in big cities and their surrounding districts.

-- Q35. Fastest-growing districts from 2024 to 2025 (only districts with at least 1 crore transactions in 2024).
WITH district_years AS (
    SELECT state, district,
           SUM(CASE WHEN year = 2024 THEN txn_count ELSE 0 END) AS txns_2024,
           SUM(CASE WHEN year = 2025 THEN txn_count ELSE 0 END) AS txns_2025
    FROM map_transaction
    WHERE year IN (2024, 2025)
    GROUP BY state, district
)
SELECT state, district,
       ROUND(txns_2024 / 10000000, 2) AS crore_2024,
       ROUND(txns_2025 / 10000000, 2) AS crore_2025,
       ROUND((txns_2025 - txns_2024) * 100 / txns_2024, 1) AS growth_pct
FROM district_years
WHERE txns_2024 >= 10000000
ORDER BY growth_pct DESC
LIMIT 10;
-- The 1 crore minimum stops tiny districts with a small base from showing huge but meaningless growth.
-- Insight: [run and send result]

-- Q36. Districts whose average transaction value in 2025 is at least 1.5 times their state's average.
WITH district_totals AS (
    SELECT state, district, SUM(txn_amount) AS amt, SUM(txn_count) AS cnt
    FROM map_transaction
    WHERE year = 2025
    GROUP BY state, district
),
compared AS (
    SELECT state, district,
           amt / cnt AS district_avg,
           SUM(amt) OVER (PARTITION BY state) / SUM(cnt) OVER (PARTITION BY state) AS state_avg
    FROM district_totals
)
SELECT state, district,
       ROUND(district_avg, 0) AS district_avg_value,
       ROUND(state_avg, 0) AS state_avg_value,
       ROUND(district_avg / state_avg, 2) AS times_state_avg
FROM compared
WHERE district_avg >= 1.5 * state_avg
ORDER BY times_state_avg DESC;
-- 7 districts have an average transaction value at least 1.5 times their state's average.
-- The biggest gaps are Muzaffarabad (₹2,712 vs ₹1,113 for Jammu & Kashmir, 2.44 times) and Shi Yomi in Arunachal Pradesh (₹2,721 vs ₹1,218, 2.23 times).
-- Most of these are remote or border districts, where fewer transactions mean a few large payments can push the average up.

-- ===================== USERS, MERCHANTS AND VALUE =====================

-- Q37. Average transaction value (amount ÷ count) by state in 2025, top 10.
select state, round(sum(txn_amount) / sum(txn_count), 2) as avg_transaction
from map_transaction
where year = 2025
group by state
order by avg_transaction desc
limit 10;
-- The highest average values were in smaller states and UTs: Manipur (about ₹1,719), Ladakh (about ₹1,690) and Nagaland (about ₹1,479).
-- Telangana is the only state from the top 3 by number of transactions (Q15) that is also in this list, at about ₹1,331.
-- So the states with the most transactions are not the ones with the biggest transactions.

-- Q38. Transactions per registered user by state in 2025 Q4, top 10.
select a.state, round(sum(a.txn_count) / sum(b.registered_users), 2) as transac_per_user
from map_transaction as a
join map_user as b
on  a.state = b.state
and a.year = b.year
and a.quarter = b.quarter
and a.district = b.district
where b.year = 2025 and b.quarter = 4
group by a.state
order by transac_per_user desc
limit 10;
-- Telangana had the most transactions per user (about 100 in the quarter, roughly 33 a month), followed by Andhra Pradesh (about 87) and Karnataka (about 81).
-- Maharashtra, which has the most transactions overall (Q15), was only 5th per user (about 57.5).
-- So Maharashtra leads because it has so many users, while users in Telangana use UPI more often.

-- Q39. How has usage per user changed between 2023 Q4 and 2025 Q4, by state?
WITH per_user AS (
    SELECT a.state, a.year,
           SUM(a.txn_count) / SUM(b.registered_users) AS txns_per_user
    FROM map_transaction AS a
    JOIN map_user AS b
      ON a.state = b.state
     AND a.year = b.year
     AND a.quarter = b.quarter
     AND a.district = b.district
    WHERE a.quarter = 4 AND a.year IN (2023, 2025)
    GROUP BY a.state, a.year
)
SELECT x.state,
       ROUND(x.txns_per_user, 1) AS per_user_2023_q4,
       ROUND(y.txns_per_user, 1) AS per_user_2025_q4,
       ROUND((y.txns_per_user - x.txns_per_user) * 100 / x.txns_per_user, 1) AS change_pct
FROM per_user AS x
JOIN per_user AS y
  ON x.state = y.state
 AND x.year = 2023
 AND y.year = 2025
ORDER BY change_pct DESC;
-- Every state used UPI more per user in 2025 Q4 than in 2023 Q4.
-- The biggest jumps were in the North-East: Manipur tripled (4.2 to 12.5 transactions per user, +200.6%), and Lakshadweep (+129.3%) and Nagaland (+88.5%) also grew fast.
-- The smallest increases were in Puducherry (+16.7%), Kerala (+20.3%) and Himachal Pradesh (+20.4%), which already had high usage.

-- Q40. Merchants per 1,000 registered users by state in 2025 Q4.
WITH m AS (
    SELECT state, SUM(registered_merchants) AS merchants
    FROM map_merchant
    WHERE year = 2025 AND quarter = 4
    GROUP BY state
),
u AS (
    SELECT state, SUM(registered_users) AS users
    FROM map_user
    WHERE year = 2025 AND quarter = 4
    GROUP BY state
)
SELECT m.state,
       m.merchants,
       u.users,
       ROUND(m.merchants * 1000 / u.users, 1) AS merchants_per_1000_users
FROM m
JOIN u ON m.state = u.state
ORDER BY merchants_per_1000_users DESC;
-- Delhi had the most merchants per 1,000 users (90.7), followed by Uttar Pradesh (88.4) and West Bengal (84.3).
-- Ladakh (11.3), Lakshadweep (21.4) and Meghalaya (22.3) had the fewest.
-- Karnataka and Telangana, which lead in transactions per user (Q38), are only in the middle here (63.2 and 68.2).

-- Q41. How has merchant coverage changed between 2023 Q4 and 2025 Q4? (merchant data is complete from 2023, see Q6)
WITH m AS (
    SELECT state, year, SUM(registered_merchants) AS merchants
    FROM map_merchant
    WHERE quarter = 4 AND year IN (2023, 2025)
    GROUP BY state, year
),
u AS (
    SELECT state, year, SUM(registered_users) AS users
    FROM map_user
    WHERE quarter = 4 AND year IN (2023, 2025)
    GROUP BY state, year
),
per_1000 AS (
    SELECT m.state, m.year, m.merchants * 1000 / u.users AS merchants_per_1000
    FROM m
    JOIN u ON m.state = u.state AND m.year = u.year
)
SELECT a.state,
       ROUND(a.merchants_per_1000, 1) AS per_1000_users_2023,
       ROUND(b.merchants_per_1000, 1) AS per_1000_users_2025,
       ROUND(b.merchants_per_1000 - a.merchants_per_1000, 1) AS change_per_1000
FROM per_1000 AS a
JOIN per_1000 AS b
  ON a.state = b.state
 AND a.year = 2023
 AND b.year = 2025
ORDER BY change_per_1000 DESC;
-- Mizoram gained the most merchant coverage, from 26.2 to 68.3 merchants per 1,000 users (+42.1), followed by Manipur (+23.7) and Lakshadweep (+18.3).
-- Coverage fell in Delhi (98.0 to 90.7), Jharkhand and Bihar, because users grew faster than merchants there.

-- ===================== VIEW FOR A DASHBOARD =====================

-- Q42. A view with one row per state per year, ready for Power BI or Excel.
CREATE OR REPLACE VIEW state_year_summary AS
SELECT a.state,
       b.region,
       b.state_type,
       a.year,
       SUM(a.txn_count) AS total_txns,
       SUM(a.txn_amount) AS total_amount,
       ROUND(SUM(a.txn_amount) / SUM(a.txn_count), 2) AS avg_txn_value
FROM map_transaction AS a
JOIN states AS b ON a.state = b.state
GROUP BY a.state, b.region, b.state_type, a.year;

SELECT * FROM state_year_summary WHERE year = 2025 ORDER BY total_txns DESC;
-- A view saves a query under a name, so a dashboard can read clean yearly numbers without repeating the joins.