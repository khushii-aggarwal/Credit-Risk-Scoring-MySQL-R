-- STEP 1: INITIAL ENVIRONMENT SETUP
CREATE DATABASE retail_banking_risk;
USE retail_banking_risk;

-- STEP 2: TABLE STRUCTURAL BLUEPRINT
CREATE TABLE historical_borrowers (
    id INT AUTO_INCREMENT PRIMARY KEY,
    serious_dlq_2yrs TINYINT,
    revolving_utilization FLOAT,
    age INT,
    number_of_time_30_59_days_past_due INT,
    debt_ratio FLOAT,
    monthly_income DECIMAL(15, 2),
    number_of_open_credit_lines INT,
    number_of_times_90_days_late INT,
    number_real_estate_loans INT,
    number_of_time_60_89_days_past_due INT,
    number_of_dependents INT
);

-- STEP 3: HIGH-SPEED SERVER-SIDE IMPORT
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/cs-training.csv' 
INTO TABLE historical_borrowers
FIELDS TERMINATED BY ',' 
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n' 
IGNORE 1 LINES
(id, serious_dlq_2yrs, revolving_utilization, age, number_of_time_30_59_days_past_due, 
 debt_ratio, @temp_monthly_income, number_of_open_credit_lines, number_of_times_90_days_late, 
 number_real_estate_loans, number_of_time_60_89_days_past_due, @temp_number_of_dependents)
SET 
    monthly_income = IF(
        TRIM(REPLACE(@temp_monthly_income, '\r', '')) = 'NA' 
        OR TRIM(REPLACE(@temp_monthly_income, '\r', '')) = '', 
        NULL, 
        TRIM(REPLACE(@temp_monthly_income, '\r', ''))
    ),
    
    number_of_dependents = IF(
        TRIM(REPLACE(@temp_number_of_dependents, '\r', '')) = 'NA' 
        OR TRIM(REPLACE(@temp_number_of_dependents, '\r', '')) = '', 
        NULL, 
        TRIM(REPLACE(@temp_number_of_dependents, '\r', ''))
    );

-- STEP 4: SANITY CHECK 
SELECT * FROM historical_borrowers LIMIT 10;

-- STEP 5: EXPLORATORY DATA ANALYSIS & ANOMALY DETECTION

-- 1. Hunt for Age Anomalies
SELECT 
    MIN(age) AS youngest_borrower, 
    MAX(age) AS oldest_borrower 
FROM historical_borrowers;

-- 2. Hunt for Distinct Values Across ALL Delinquency Columns
SELECT DISTINCT number_of_time_30_59_days_past_due AS late_30_59 FROM historical_borrowers ORDER BY late_30_59 DESC;
SELECT DISTINCT number_of_time_60_89_days_past_due AS late_60_89 FROM historical_borrowers ORDER BY late_60_89 DESC;
SELECT DISTINCT number_of_times_90_days_late AS late_90_plus FROM historical_borrowers ORDER BY late_90_plus DESC;

-- 3. Check the Missing Data (NULL) Rates
SELECT 
    COUNT(*) AS total_records,
    SUM(CASE WHEN monthly_income IS NULL THEN 1 ELSE 0 END) AS missing_income_count,
    SUM(CASE WHEN number_of_dependents IS NULL THEN 1 ELSE 0 END) AS missing_dependents_count
FROM historical_borrowers;

-- STEP 6: MEASURING IMPACT OF IMPOSSIBLE / ANOMALOUS VALUES
SELECT 
    -- Age anomaly
    SUM(CASE WHEN age < 18 THEN 1 ELSE 0 END) AS age_under_18_count,

    -- 30-59 Days Past Due
    SUM(CASE WHEN number_of_time_30_59_days_past_due BETWEEN 25 AND 95 THEN 1 ELSE 0 END) AS late_30_59_impossible_count,
    SUM(CASE WHEN number_of_time_30_59_days_past_due >= 96 THEN 1 ELSE 0 END) AS late_30_59_sentinel_count,

    -- 60-89 Days Past Due
    SUM(CASE WHEN number_of_time_60_89_days_past_due BETWEEN 13 AND 95 THEN 1 ELSE 0 END) AS late_60_89_impossible_count,
    SUM(CASE WHEN number_of_time_60_89_days_past_due >= 96 THEN 1 ELSE 0 END) AS late_60_89_sentinel_count,

    -- 90+ Days Past Due
    SUM(CASE WHEN number_of_times_90_days_late >= 96 THEN 1 ELSE 0 END) AS late_90_sentinel_count,

    -- Total unique rows impacted by ANY delinquency error
    SUM(CASE WHEN number_of_time_30_59_days_past_due > 24 
               OR number_of_time_60_89_days_past_due > 12 
               OR number_of_times_90_days_late >= 96 THEN 1 ELSE 0 END) AS total_rows_with_delinquency_anomalies
FROM historical_borrowers;

-- STEP 7: DATA CLEANING & ANOMALY TREATMENT

-- Disable Safe Updates temporarily for bulk modification
SET SQL_SAFE_UPDATES = 0;

-- 1. Clean Age Anomaly
UPDATE historical_borrowers
SET age = NULL
WHERE age < 18;

-- 2. Clean Delinquency Sentinel Values & Impossible Outliers (Convert to NULL)
UPDATE historical_borrowers
SET 
    number_of_time_30_59_days_past_due = IF(number_of_time_30_59_days_past_due >= 96, NULL, number_of_time_30_59_days_past_due),
    number_of_time_60_89_days_past_due = IF(number_of_time_60_89_days_past_due >= 96, NULL, number_of_time_60_89_days_past_due),
    number_of_times_90_days_late = IF(number_of_times_90_days_late >= 96, NULL, number_of_times_90_days_late);

-- Re-enable Safe Updates
SET SQL_SAFE_UPDATES = 1;

-- STEP 8: POST-CLEANING VERIFICATION
SELECT 
    MIN(age) AS clean_min_age,
    MAX(number_of_time_30_59_days_past_due) AS clean_max_30_59,
    MAX(number_of_time_60_89_days_past_due) AS clean_max_60_89,
    MAX(number_of_times_90_days_late) AS clean_max_90_plus
FROM historical_borrowers;

-- STEP 9: AUDITING REMAINING FEATURES WITH DEFINED THRESHOLDS
SELECT 
    -- 1. Extreme Utilization Anomalies (> 13)
    SUM(CASE WHEN revolving_utilization > 13 THEN 1 ELSE 0 END) AS extreme_util_count,
    
    -- 2. Extreme Debt Ratio Anomalies (> 5000)
    SUM(CASE WHEN debt_ratio > 5000 THEN 1 ELSE 0 END) AS extreme_debt_ratio_count,
    
    -- 3. High Real Estate Loan Counts (> 20)
    SUM(CASE WHEN number_real_estate_loans > 20 THEN 1 ELSE 0 END) AS high_real_estate_count
FROM historical_borrowers;

-- STEP 10: CLEANING EXTREME UTILIZATION, DEBT RATIO & REAL ESTATE OUTLIERS

SET SQL_SAFE_UPDATES = 0;

UPDATE historical_borrowers
SET 
    revolving_utilization = IF(revolving_utilization > 13, NULL, revolving_utilization),
    debt_ratio = IF(debt_ratio > 5000, NULL, debt_ratio),
    number_real_estate_loans = IF(number_real_estate_loans > 20, NULL, number_real_estate_loans);

SET SQL_SAFE_UPDATES = 1;

-- Verification Check
SELECT 
    MAX(revolving_utilization) AS max_clean_util,
    MAX(debt_ratio) AS max_clean_debt_ratio,
    MAX(number_real_estate_loans) AS max_clean_real_estate
FROM historical_borrowers;

-- STEP 11: MISSING VALUE IMPUTATION & FEATURE INDICATORS

SET SQL_SAFE_UPDATES = 0;

-- 1. Add binary flags to preserve missingness patterns
ALTER TABLE historical_borrowers
ADD COLUMN is_income_missing TINYINT DEFAULT 0,
ADD COLUMN is_dependents_missing TINYINT DEFAULT 0;

UPDATE historical_borrowers
SET 
    is_income_missing = IF(monthly_income IS NULL, 1, 0),
    is_dependents_missing = IF(number_of_dependents IS NULL, 1, 0);

-- 2. Impute NULL dependents with 0 (mode/most common assumption)
UPDATE historical_borrowers
SET number_of_dependents = 0
WHERE number_of_dependents IS NULL;

SET SQL_SAFE_UPDATES = 1;

-- Verification Check
SELECT 
    COUNT(*) AS total_rows,
    SUM(is_income_missing) AS missing_income_flag_count,
    SUM(CASE WHEN number_of_dependents IS NULL THEN 1 ELSE 0 END) AS remaining_null_dependents
FROM historical_borrowers;

-- STEP 12: EXPLORATORY DATA ANALYSIS (EDA) & RISK PROFILING

-- 1. Baseline Portfolio Default Rate
SELECT 
    COUNT(*) AS total_borrowers,
    SUM(serious_dlq_2yrs) AS total_defaulters,
    ROUND(AVG(serious_dlq_2yrs) * 100, 2) AS overall_default_rate_pct
FROM historical_borrowers;

-- 2. Default Risk: Missing Income vs. Reported Income Cohorts
SELECT 
    is_income_missing,
    COUNT(*) AS borrower_count,
    SUM(serious_dlq_2yrs) AS defaulter_count,
    ROUND(AVG(serious_dlq_2yrs) * 100, 2) AS default_rate_pct
FROM historical_borrowers
GROUP BY is_income_missing;

-- 3. Default Risk by Age Bracket
SELECT 
    CASE 
        WHEN age IS NULL THEN 'Unknown'
        WHEN age < 30 THEN '1. Under 30'
        WHEN age BETWEEN 30 AND 44 THEN '2. 30-44'
        WHEN age BETWEEN 45 AND 59 THEN '3. 45-59'
        WHEN age BETWEEN 60 AND 74 THEN '4. 60-74'
        ELSE '5. 75+'
    END AS age_group,
    COUNT(*) AS total_borrowers,
    ROUND(AVG(serious_dlq_2yrs) * 100, 2) AS default_rate_pct
FROM historical_borrowers
GROUP BY age_group
ORDER BY age_group;

-- STEP 13: DELINQUENCY ESCALATION & UTILIZATION RISK PROFILING

-- 1. Delinquency Escalation: How past 30-59 day late payments impact default risk
SELECT 
    CASE 
        WHEN number_of_time_30_59_days_past_due IS NULL THEN 'Missing'
        WHEN number_of_time_30_59_days_past_due = 0 THEN '0 Times'
        WHEN number_of_time_30_59_days_past_due = 1 THEN '1 Time'
        WHEN number_of_time_30_59_days_past_due = 2 THEN '2 Times'
        ELSE '3+ Times'
    END AS late_30_59_category,
    COUNT(*) AS total_borrowers,
    ROUND(AVG(serious_dlq_2yrs) * 100, 2) AS default_rate_pct
FROM historical_borrowers
GROUP BY late_30_59_category
ORDER BY default_rate_pct ASC;

-- 2. Utilization Risk Bands: How credit limit usage impacts default risk
SELECT 
    CASE 
        WHEN revolving_utilization IS NULL THEN 'Missing/Anomaly'
        WHEN revolving_utilization <= 0.30 THEN '1. Low (0-30%)'
        WHEN revolving_utilization <= 0.70 THEN '2. Moderate (30-70%)'
        WHEN revolving_utilization <= 1.00 THEN '3. High (70-100%)'
        ELSE '4. Over Limit (>100%)'
    END AS utilization_band,
    COUNT(*) AS total_borrowers,
    ROUND(AVG(serious_dlq_2yrs) * 100, 2) AS default_rate_pct
FROM historical_borrowers
GROUP BY utilization_band
ORDER BY utilization_band;

-- STEP 14: RISK SEGMENTATION MATRIX
SELECT 
    CASE 
        WHEN revolving_utilization <= 0.30 THEN 'Low Util (<=30%)'
        WHEN revolving_utilization <= 0.70 THEN 'Med Util (30-70%)'
        ELSE 'High Util (>70%)'
    END AS utilization_tier,
    CASE 
        WHEN number_of_time_30_59_days_past_due = 0 THEN 'No Late Payments'
        ELSE '1+ Late Payments'
    END AS delinquency_tier,
    COUNT(*) AS total_borrowers,
    ROUND(AVG(serious_dlq_2yrs) * 100, 2) AS default_rate_pct
FROM historical_borrowers
GROUP BY utilization_tier, delinquency_tier
ORDER BY default_rate_pct ASC;

-- STEP 15: DEBT-TO-INCOME (DTI) CAPACITY ANALYSIS

SELECT 
    CASE 
        WHEN is_income_missing = 1 THEN '0. Missing Income'
        WHEN debt_ratio <= 0.20 THEN '1. Low Debt (<=20%)'
        WHEN debt_ratio <= 0.40 THEN '2. Moderate Debt (20-40%)'
        WHEN debt_ratio <= 0.60 THEN '3. High Debt (40-60%)'
        ELSE '4. Critical Debt (>60%)'
    END AS dti_tier,
    COUNT(*) AS total_borrowers,
    ROUND(AVG(serious_dlq_2yrs) * 100, 2) AS default_rate_pct
FROM historical_borrowers
GROUP BY dti_tier
ORDER BY dti_tier;

-- STEP 16: PORTFOLIO RISK SEGMENTATION SUMMARY
SELECT 
    CASE 
        WHEN number_of_time_30_59_days_past_due = 0 
             AND revolving_utilization <= 0.30 THEN '1. Prime (Low Risk)'
        WHEN number_of_time_30_59_days_past_due = 0 
             AND revolving_utilization <= 0.70 THEN '2. Near-Prime (Moderate Risk)'
        ELSE '3. Subprime (High Risk)'
    END AS risk_tier,
    COUNT(*) AS borrower_count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM historical_borrowers), 2) AS portfolio_share_pct,
    SUM(serious_dlq_2yrs) AS total_defaulters,
    ROUND(AVG(serious_dlq_2yrs) * 100, 2) AS default_rate_pct
FROM historical_borrowers
GROUP BY risk_tier
ORDER BY risk_tier;

-- STEP 17: LOSS CONCENTRATION & DEFICIT CONTRIBUTION ANALYSIS
SELECT 
    risk_tier,
    total_defaulters,
    ROUND(total_defaulters * 100.0 / (SELECT SUM(serious_dlq_2yrs) FROM historical_borrowers), 2) AS pct_of_total_defaults
FROM (
    SELECT 
        CASE 
            WHEN number_of_time_30_59_days_past_due = 0 
                 AND revolving_utilization <= 0.30 THEN '1. Prime (Low Risk)'
            WHEN number_of_time_30_59_days_past_due = 0 
                 AND revolving_utilization <= 0.70 THEN '2. Near-Prime (Moderate Risk)'
            ELSE '3. Subprime (High Risk)'
        END AS risk_tier,
        SUM(serious_dlq_2yrs) AS total_defaulters
    FROM historical_borrowers
    GROUP BY risk_tier
) AS tier_summary
ORDER BY risk_tier;

-- STEP 18: FINAL CLEAN MODELING VIEW CREATION 
DESCRIBE historical_borrowers;

CREATE OR REPLACE VIEW v_credit_risk_cleaned_dataset AS
SELECT 
    id,
    serious_dlq_2yrs,
    revolving_utilization,
    age,
    number_of_time_30_59_days_past_due,
    debt_ratio,
    monthly_income,
    number_of_open_credit_lines,
    number_of_times_90_days_late,
    number_real_estate_loans,
    number_of_time_60_89_days_past_due,
    number_of_dependents,
    is_income_missing,
    is_dependents_missing
FROM historical_borrowers;

-- Verify View Row Count
SELECT COUNT(*) AS final_view_row_count FROM v_credit_risk_cleaned_dataset;

SELECT * FROM v_credit_risk_cleaned_dataset;