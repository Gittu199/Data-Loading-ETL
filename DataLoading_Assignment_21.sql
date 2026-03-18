-- ============================================================
--         DATA LOADING (ETL) - ASSIGNMENT ANSWERS
--              File: DataLoading_Assignment_21.sql
-- ============================================================

-- Dataset Reference:
-- +----------+-------------+--------------+------------+
-- | Order_ID | Customer_ID | Sales_Amount | Order_Date |
-- +----------+-------------+--------------+------------+
-- | O101     | C001        | 4500         | 12-01-2024 |
-- | O102     | C002        | Null         | 15-01-2024 |
-- | O103     | C003        | 3200         | 2024/01/18 |
-- | O101     | C001        | 4500         | 12-01-2024 | 
-- | O104     | C004        |Three Thousand| 20-01-2024 |
-- | O105     | C005        | 5100         | 25-01-2024 |
-- +----------+-------------+--------------+------------+

-- ============================================================
-- Q1. DATA UNDERSTANDING
-- Identify all data quality issues present in the dataset
-- that can cause problems during data loading.
-- ============================================================

/*
ANSWER - Q1: Data Quality Issues Identified

  1. DUPLICATE PRIMARY KEY:
     - Order_ID O101 appears TWICE (Row 1 and Row 4), which violates
       the uniqueness constraint of the Primary Key.

  2. MISSING VALUE (NULL):
     - Order_ID O102 has NULL in the Sales_Amount column.
       A NULL in a numeric/financial column can break aggregation
       queries and cause ETL pipeline failures.

  3. INVALID DATA TYPE:
     - Order_ID O104 has "Three Thousand" (text) in Sales_Amount,
       which should be a numeric (DECIMAL) column.

  4. INCONSISTENT DATE FORMAT:
     - Two different date formats exist in Order_Date:
         a) DD-MM-YYYY  (e.g., 12-01-2024, 15-01-2024, 25-01-2024)
         b) YYYY/MM/DD  (e.g., 2024/01/18)
       This inconsistency will cause parsing errors during loading.

  5. DUPLICATE RECORD (Full Row Duplicate):
     - Row 1 and Row 4 are completely identical (O101, C001, 4500,
       12-01-2024), indicating data duplication beyond just the key.
*/


-- ============================================================
-- Q2. PRIMARY KEY VALIDATION
-- Assume Order_ID is the Primary Key.
-- a) Is the dataset violating the Primary Key rule?
-- b) Which record(s) cause this violation?
-- ============================================================

-- SQL to detect Primary Key violations:
SELECT
    Order_ID,
    COUNT(*) AS occurrence_count
FROM sales_orders
GROUP BY Order_ID
HAVING COUNT(*) > 1;

/*
ANSWER - Q2:

  a) YES, the dataset IS violating the Primary Key rule.
     A Primary Key must be UNIQUE and NOT NULL for every record.
     Order_ID O101 appears twice, which breaks the uniqueness rule.

  b) Records causing the violation:
     - Row 1: O101 | C001 | 4500 | 12-01-2024
     - Row 4: O101 | C001 | 4500 | 12-01-2024  <-- DUPLICATE

     Both rows share the same Order_ID (O101).
     When loaded into a SQL table with a PRIMARY KEY constraint,
     the second insertion of O101 will throw:
     ERROR: Duplicate entry 'O101' for key 'PRIMARY'
*/


-- ============================================================
-- Q3. MISSING VALUE ANALYSIS
-- Which column(s) contain missing values?
-- a) List the affected records
-- b) Explain why loading these records without handling
--    missing values is risky
-- ============================================================

-- SQL to detect missing values in Sales_Amount:
SELECT *
FROM sales_orders
WHERE Sales_Amount IS NULL;

/*
ANSWER - Q3:

  Column with missing value: Sales_Amount

  a) Affected Record:
     - Order_ID: O102 | Customer_ID: C002 | Sales_Amount: NULL
       | Order_Date: 15-01-2024

  b) Risks of Loading Records with Missing Values:

     i.  INCORRECT AGGREGATIONS:
         SUM(Sales_Amount) or AVG(Sales_Amount) will ignore NULL rows
         in some tools or return NULL entirely, leading to wrong KPIs
         on BI dashboards.

     ii. CONSTRAINT VIOLATIONS:
         If the SQL table defines Sales_Amount as NOT NULL or DECIMAL
         NOT NULL, the INSERT will fail with a constraint error and
         the entire batch load may be rejected.

     iii. DOWNSTREAM PIPELINE FAILURES:
          ETL transformations (e.g., calculating revenue, tax, margin)
          that perform arithmetic on Sales_Amount will produce NULL
          results or runtime errors, breaking downstream processes.
*/


-- ============================================================
-- Q4. DATA TYPE VALIDATION
-- Identify records where Sales_Amount violates expected
-- data type rules.
-- a) Which record(s) will fail numeric validation?
-- b) What would happen if this dataset is loaded into a SQL
--    table with Sales_Amount as DECIMAL?
-- ============================================================

-- SQL to simulate type check (PostgreSQL example):
SELECT *
FROM sales_orders
WHERE Sales_Amount ~ '[^0-9.]';
-- (In MySQL you can use REGEXP; in SQL Server use ISNUMERIC)

/*
ANSWER - Q4:

  a) Record failing numeric validation:
     - Order_ID: O104 | Customer_ID: C004
       | Sales_Amount: "Three Thousand" | Order_Date: 20-01-2024

     "Three Thousand" is a text/string value, not a valid number.

  b) What happens when loaded into a SQL table with DECIMAL:

     The database engine will throw a TYPE CONVERSION ERROR:

       ERROR: Invalid input syntax for type numeric: "Three Thousand"

     Consequences:
       - The INSERT statement for O104 will FAIL and be ROLLED BACK.
       - If loading in batch mode, the ENTIRE BATCH may be rejected
         depending on the error handling strategy (abort on error).
       - The ETL job will terminate or log a critical failure,
         requiring manual intervention before re-loading.
*/


-- ============================================================
-- Q5. DATE FORMAT CONSISTENCY
-- The Order_Date column has multiple formats.
-- a) List all date formats present in the dataset
-- b) Why is this a problem during data loading?
-- ============================================================

/*
ANSWER - Q5:

  a) Date Formats Present in the Dataset:

     Format 1: DD-MM-YYYY  (Hyphen separated, Day first)
       - 12-01-2024  (Order O101)
       - 15-01-2024  (Order O102)
       - 20-01-2024  (Order O104)
       - 25-01-2024  (Order O105)

     Format 2: YYYY/MM/DD  (Slash separated, Year first - ISO-like)
       - 2024/01/18  (Order O103)

  b) Why This is a Problem During Data Loading:

     i.  PARSING FAILURE:
         SQL databases expect a single, consistent date format
         (e.g., YYYY-MM-DD). If the ETL parser is configured for
         DD-MM-YYYY, then "2024/01/18" will throw a parse error and
         fail to load.

     ii. SILENT DATA CORRUPTION:
         Some parsers may load the wrong date silently. For example,
         "12-01-2024" could be misread as December 1st (MM-DD-YYYY)
         instead of January 12th (DD-MM-YYYY), corrupting the data
         without raising any error.

     iii. BI REPORTING ERRORS:
          Inconsistent dates result in incorrect time-series analysis,
          wrong month/quarter groupings, and misleading trend charts
          on dashboards.
*/


-- ============================================================
-- Q6. LOAD READINESS DECISION
-- a) Should this dataset be loaded directly into the database?
-- b) Justify with at least three reasons
-- ============================================================

/*
ANSWER - Q6:

  a) NO — This dataset should NOT be loaded directly into the database.

  b) Justification (Three Reasons):

     Reason 1 - PRIMARY KEY VIOLATION:
       Order_ID O101 appears twice. Loading this as-is will either
       throw a duplicate key error (crashing the load) or silently
       insert corrupt duplicate data, both of which are unacceptable.

     Reason 2 - INVALID DATA TYPE:
       Sales_Amount for O104 contains "Three Thousand" (a string).
       A DECIMAL column cannot accept this value. The load will fail
       and financial calculations will be incorrect.

     Reason 3 - INCONSISTENT DATE FORMATS:
       Two different date formats (DD-MM-YYYY and YYYY/MM/DD) exist
       in Order_Date. The database cannot reliably parse both formats
       simultaneously, leading to load errors or silent date corruption.

     Reason 4 (Bonus) - MISSING VALUES:
       O102 has NULL in Sales_Amount. Without handling this, revenue
       aggregations and KPI calculations will be inaccurate or fail.
*/


-- ============================================================
-- Q7. PRE-LOAD VALIDATION CHECKLIST
-- List the exact pre-load validation checks to perform
-- before loading this dataset.
-- ============================================================

/*
ANSWER - Q7: Pre-Load Validation Checklist

  CHECK 1 — Primary Key Uniqueness:
    Verify that Order_ID has no duplicate values.
    Action: Run GROUP BY Order_ID HAVING COUNT(*) > 1.

  CHECK 2 — NULL / Missing Value Check:
    Verify that no mandatory columns (Sales_Amount, Order_Date,
    Customer_ID) contain NULL or empty values.
    Action: WHERE Sales_Amount IS NULL OR Customer_ID IS NULL.

  CHECK 3 — Data Type Validation:
    Verify that Sales_Amount contains only numeric values.
    Action: Regex check or TRY_CAST to DECIMAL; flag non-numeric rows.

  CHECK 4 — Date Format Validation:
    Verify that all Order_Date values conform to a single standard
    format (e.g., YYYY-MM-DD).
    Action: Use regex or STR_TO_DATE and flag rows that fail parsing.

  CHECK 5 — Duplicate Row Detection:
    Check for fully duplicate rows (all columns identical).
    Action: SELECT *, COUNT(*) GROUP BY all columns HAVING COUNT > 1.

  CHECK 6 — Referential Integrity (if applicable):
    Verify that Customer_ID values exist in the Customers master table.
    Action: LEFT JOIN with Customers table and flag unmatched records.

  CHECK 7 — Value Range / Business Rule Check:
    Verify that Sales_Amount > 0 (negative or zero sales are invalid).
    Action: WHERE Sales_Amount <= 0.

  CHECK 8 — Row Count Reconciliation:
    Confirm source row count matches expected count before loading.
    Action: Compare COUNT(*) of source file vs. expected record count.
*/


-- ============================================================
-- Q8. CLEANING STRATEGY
-- Describe step-by-step cleaning actions to make the dataset
-- load-ready.
-- ============================================================

-- STEP 1: Remove fully duplicate rows (keep one occurrence of O101)
DELETE FROM staging_sales_orders
WHERE Order_ID = 'O101'
  AND ctid NOT IN (
      SELECT MIN(ctid)
      FROM staging_sales_orders
      WHERE Order_ID = 'O101'
  );
-- (Use ROW_NUMBER() in SQL Server/MySQL for the same purpose)

-- STEP 2: Handle NULL Sales_Amount for O102
-- Option A: Set to 0 (if no sale occurred)
UPDATE staging_sales_orders
SET Sales_Amount = 0
WHERE Order_ID = 'O102' AND Sales_Amount IS NULL;

-- Option B: Remove the record if it is invalid/unconfirmed
-- DELETE FROM staging_sales_orders WHERE Order_ID = 'O102';

-- STEP 3: Fix invalid data type for O104 (convert text to number)
UPDATE staging_sales_orders
SET Sales_Amount = 3000
WHERE Order_ID = 'O104' AND Sales_Amount = 'Three Thousand';

-- STEP 4: Standardize all Order_Date values to YYYY-MM-DD
UPDATE staging_sales_orders
SET Order_Date = STR_TO_DATE(Order_Date, '%d-%m-%Y')
WHERE Order_Date LIKE '__-__-____';

UPDATE staging_sales_orders
SET Order_Date = STR_TO_DATE(Order_Date, '%Y/%m/%d')
WHERE Order_Date LIKE '____/__ /__';

/*
ANSWER - Q8 (Summary of Cleaning Steps):

  Step 1: Identify and remove duplicate rows (O101 duplicate removed).
  Step 2: Handle NULL in Sales_Amount for O102 — set to 0 or remove.
  Step 3: Convert "Three Thousand" in O104 to numeric value 3000.
  Step 4: Standardize all Order_Date values to YYYY-MM-DD format.
  Step 5: Re-run the Pre-Load Validation Checklist (Q7) to confirm
          all issues are resolved before final load.
*/


-- ============================================================
-- Q9. LOADING STRATEGY SELECTION
-- Assume this dataset represents daily sales data.
-- a) Full Load or Incremental Load?
-- b) Justify your choice.
-- ============================================================

/*
ANSWER - Q9:

  a) Recommended Strategy: INCREMENTAL LOAD (Delta Load)

  b) Justification:

     i.  DAILY DATA GROWTH:
         Since this is daily sales data, new records are added every
         day. A Full Load would reload ALL historical data daily,
         which is inefficient and time-consuming as the dataset grows.

     ii. PERFORMANCE EFFICIENCY:
         Incremental Load processes ONLY new or changed records
         (identified by Order_Date or a last-modified timestamp),
         significantly reducing processing time and database load.

     iii. AVOIDING DUPLICATION RISK:
          A Full Load re-inserts all records every day, increasing
          the risk of creating duplicates if upsert logic is not
          perfectly implemented. Incremental Load targets only
          new/updated rows, reducing this risk.

     iv.  WHEN FULL LOAD IS APPROPRIATE (for reference):
          Full Load is suitable for small, static reference/lookup
          tables or when the entire dataset is replaced daily
          (e.g., a daily snapshot table).
*/


-- ============================================================
-- Q10. BI IMPACT SCENARIO
-- Dataset loaded without cleaning, connected to BI dashboard.
-- a) Incorrect results in Total Sales KPI?
-- b) Which records cause misleading insights?
-- c) Why would BI tools not detect these issues automatically?
-- ============================================================

/*
ANSWER - Q10:

  a) Incorrect Results in Total Sales KPI:

     If loaded without cleaning, the Total Sales KPI would show:
       4500 + NULL + 3200 + 4500 + "Three Thousand" + 5100

     Outcomes (depending on BI tool behavior):
       - NULL is excluded from SUM → Total becomes 17300 instead of
         the correct 16800 (after removing the duplicate O101).
       - "Three Thousand" is either excluded (causing understated
         total) or crashes the numeric aggregation entirely.
       - The duplicate O101 (4500) is counted TWICE, inflating
         Total Sales by 4500.

     The CORRECT cleaned Total Sales = 3200 + 3000 + 5100 + 4500
                                     = 15800
     The DIRTY loaded Total may show = 17300 or more — INCORRECT.

  b) Records Causing Misleading Insights:

     - O101 (Duplicate): Counted twice → inflates revenue by 4500.
     - O102 (NULL Sales_Amount): Excluded from SUM → understates
       revenue; misleads stakeholders about actual order volume.
     - O104 ("Three Thousand"): Text value excluded from numeric
       aggregation → revenue understated by 3000.
     - O103 (wrong date format): May appear in wrong month/quarter
       in time-series charts → misleads trend analysis.

  c) Why BI Tools Would NOT Detect These Issues Automatically:

     i.  BI tools (Power BI, Tableau, Looker) treat loaded data as
         TRUSTED SOURCE. They do not perform data quality validation;
         they simply visualize what is in the database.

     ii. NULL values are silently excluded from SUM/AVG by default
         in most BI tools without raising any alert or warning to
         the analyst.

     iii. Duplicates appear as legitimate records to a BI tool.
          Without explicit deduplication logic, the tool has no way
          to know that O101 appearing twice is an error vs. a
          genuine repeat transaction.

     iv. Data type issues (like "Three Thousand") are handled at
         the DATABASE/ETL layer. If they somehow make it into the
         table as a string column, BI tools will display them as
         text and exclude them from numeric calculations silently.
*/

-- ============================================================
--                      END OF ASSIGNMENT
--              DataLoading_Assignment_21.sql
-- ============================================================
