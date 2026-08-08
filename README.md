# Credit Risk Scoring & Underwriting Pipeline (MySQL + R)

An end-to-end econometric and credit risk modeling pipeline built using **MySQL** for data staging and **R** for statistical modeling, ROC evaluation, and underwriting risk tiering.

---

## Project Overview
This project develops a predictive credit scoring model to evaluate 2-year borrower default risk (`serious_dlq_2yrs`) across 150,000 credit applicants using data sourced from Kaggle's *Give Me Some Credit* dataset. 

The pipeline addresses extreme class imbalance (~6.5% default rate) by optimizing classification decision thresholds and segmenting applicants into actionable operational risk tiers.

---

## Technical Workflow & Methodology

1. **Data Staging (MySQL):** Staged raw applicant data in a structured relational database for downstream extraction.
2. **Missingness Indicator Engineering (R):** Handled missing predictor values (`monthly_income`, `number_of_dependents`) using zero-imputation paired with binary missingness indicators (`is_income_missing`) to retain over 6,700 rows without introducing selection bias.
3. **Econometric Estimation (R):** Fitted a Binomial Logistic Regression model on an 80/20 train/test split.
4. **Discriminatory Power Evaluation:** Measured model performance using ROC curve analysis and Area Under the Curve (AUC).
5. **Threshold Optimization:** Adjusted classification cutoff from 0.50 down to 0.15 to prioritize the high cost of undetected defaults.
6. **Risk Tier Classification:** Categorized applicants into three distinct business risk bands for automated underwriting rules.

---

## Econometric Model Results

| Predictor Variable | Odds Ratio (OR) | P-Value | Risk Interpretation |
| :--- | :--- | :--- | :--- |
| **`revolving_utilization`** | **5.61** | $< 2\times 10^{-16}$ | High balance relative to credit limit increases default odds by 5.61x. |
| **`number_of_times_90_days_late`** | **1.96** | $< 2\times 10^{-16}$ | Severe delinquency increases default risk by 96.4% per occurrence. |
| **`number_of_time_60_89_days_past_due`** | **1.87** | $< 2\times 10^{-16}$ | Moderate delinquency increases default risk by 86.7% per occurrence. |
| **`is_income_missing`** | **1.26** | 0.0232 | Omitting income data increases default probability by 26.2%. |
| **`age`** | **0.98** | $< 2\times 10^{-16}$ | Each additional year of age reduces default odds by 2.0%. |

---

## Model Evaluation & Threshold Tuning

* **Model Discrimination:** **AUC = 0.8453** on unseen test data, demonstrating strong predictive separation between defaulters and non-defaulters.
* **Sensitivity Optimization:** Shifting the probability threshold from **0.50 to 0.15** boosted default capture rate (Sensitivity) from **17.3% to 49.16%**, significantly reducing false negatives.

---

## Underwriting Policy Risk Tiers

| Risk Tier | Score Band | Total Applicants | Actual Defaults | Default Rate | Strategic Business Action |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Low Risk** | $< 10\%$ | 7,020 | 205 | **2.92%** | **Auto-Approve** (Streamlined processing) |
| **Medium Risk** | $10\% - 25\%$ | 920 | 162 | **17.61%** | **Manual Review** (Request proof of income/assets) |
| **High Risk** | $> 25\%$ | 366 | 182 | **49.73%** | **Auto-Decline** (Require collateral/guarantor) |

---

## Repository Contents

* `01_database_setup.sql`: MySQL queries for schema creation, data loading, and staging views.
* `02_credit_scoring_model.R`: R script for data cleaning, modeling, ROC calculation, and visualization.
* `credit_risk_predictions.csv`: Exported test dataset containing predicted probabilities and assigned risk tiers.
* `roc_curve.png`: Receiver Operating Characteristic (ROC) curve plot.
* `risk_tier_distribution.png`: Bar plot illustrating default rates across assigned risk bands.
