-- PhonePe Pulse UPI Analysis: database setup
-- Author: Mariyam Merchant
-- Data: PhonePe Pulse (github.com/PhonePe/pulse), 2018 Q1 to 2026 Q2
--
-- Steps in this file:
--   1. Create the database and the 5 tables
--   2. Load the CSV files into each table (done with MySQL Workbench's Table Data Import Wizard)
--   3. Check row counts
--   4. Add primary and foreign keys
--
-- Note: the first line deletes the database if it already exists, so the setup can be run again from scratch.

-- ===================== 1. CREATE DATABASE AND TABLES =====================

DROP DATABASE IF EXISTS phonepe_pulse;
CREATE DATABASE phonepe_pulse;
USE phonepe_pulse;

-- One row per state/UT, with its full name, region and type (State or UT)
CREATE TABLE states (
    state       VARCHAR(50),
    state_name  VARCHAR(50),
    region      VARCHAR(40),
    state_type  VARCHAR(40)
);

-- State-level number of transactions by year, quarter and payment category (P2P, Retail, etc.)
CREATE TABLE agg_transaction (
    state      VARCHAR(50),
    year       INT,
    quarter    INT,
    category   VARCHAR(40),
    txn_count  BIGINT
);

-- District-level number and value (in rupees) of transactions by year and quarter
CREATE TABLE map_transaction (
    state       VARCHAR(50),
    year        INT,
    quarter     INT,
    district    VARCHAR(50),
    txn_count   BIGINT,
    txn_amount  DECIMAL(18,2)
);

-- District-level registered users by year and quarter
CREATE TABLE map_user (
    state             VARCHAR(50),
    year              INT,
    quarter           INT,
    district          VARCHAR(50),
    registered_users  INT
);

-- District-level registered merchants by year and quarter
CREATE TABLE map_merchant (
    state                 VARCHAR(50),
    year                  INT,
    quarter               INT,
    district              VARCHAR(50),
    registered_merchants  INT
);

-- ===================== 2. LOAD DATA =====================
-- states and agg_transaction were loaded with MySQL Workbench's Table Data Import Wizard.
-- The three district-level tables are large, so they were loaded with LOAD DATA, which is faster and loads every row.
-- (The Import Wizard skipped many rows without showing an error, so I switched to LOAD DATA and checked the row counts.)
-- Before running, change 'path/to/...' to the folder where the CSV files are saved.
-- TRIM removes the hidden '\r' at the end of each line in Windows CSV files.

LOAD DATA LOCAL INFILE 'path/to/map_transaction.csv'
INTO TABLE map_transaction
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(state, year, quarter, district, txn_count, @amount)
SET txn_amount = TRIM(TRAILING '\r' FROM @amount);

LOAD DATA LOCAL INFILE 'path/to/map_user.csv'
INTO TABLE map_user
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(state, year, quarter, district, @users)
SET registered_users = TRIM(TRAILING '\r' FROM @users);

LOAD DATA LOCAL INFILE 'path/to/map_merchant.csv'
INTO TABLE map_merchant
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(state, year, quarter, district, @merchants)
SET registered_merchants = TRIM(TRAILING '\r' FROM @merchants);

-- ===================== 3. ROW COUNTS =====================

SELECT COUNT(*) FROM states;
SELECT COUNT(*) FROM agg_transaction;
SELECT COUNT(*) FROM map_transaction;
SELECT COUNT(*) FROM map_user;
SELECT COUNT(*) FROM map_merchant;
-- Expected: map_transaction 26,616 rows, map_user 26,622 rows, map_merchant 24,737 rows.


-- ===================== 4. KEYS =====================

-- Primary keys: one row per state, or per state + year + quarter (+ category or district)
ALTER TABLE states
ADD PRIMARY KEY (state);

ALTER TABLE agg_transaction
ADD PRIMARY KEY (state, year, quarter, category);

ALTER TABLE map_transaction
ADD PRIMARY KEY (state, year, quarter, district);

ALTER TABLE map_user
ADD PRIMARY KEY (state, year, quarter, district);

ALTER TABLE map_merchant
ADD PRIMARY KEY (state, year, quarter, district);

-- Foreign keys: every table links to the states table
ALTER TABLE agg_transaction
ADD FOREIGN KEY (state) REFERENCES states(state);

ALTER TABLE map_transaction
ADD FOREIGN KEY (state) REFERENCES states(state);

ALTER TABLE map_user
ADD FOREIGN KEY (state) REFERENCES states(state);

ALTER TABLE map_merchant
ADD FOREIGN KEY (state) REFERENCES states(state);

-- Check that all 4 foreign keys were created
SELECT TABLE_NAME, CONSTRAINT_NAME
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'phonepe_pulse'
  AND REFERENCED_TABLE_NAME = 'states';