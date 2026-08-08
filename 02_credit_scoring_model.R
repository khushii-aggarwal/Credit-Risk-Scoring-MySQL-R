# 1. Loading exported dataset
credit_data <- read.csv(file.choose())

# 2. Checking basic structure
str(credit_data)

# 3. Forcing all count and indicator columns to numeric
credit_data$number_of_time_30_59_days_past_due <- as.numeric(as.character(credit_data$number_of_time_30_59_days_past_due))
credit_data$number_of_times_90_days_late        <- as.numeric(as.character(credit_data$number_of_times_90_days_late))
credit_data$number_of_time_60_89_days_past_due <- as.numeric(as.character(credit_data$number_of_time_60_89_days_past_due))
credit_data$number_of_open_credit_lines        <- as.numeric(as.character(credit_data$number_of_open_credit_lines))
credit_data$number_real_estate_loans            <- as.numeric(as.character(credit_data$number_real_estate_loans))
credit_data$number_of_dependents                <- as.numeric(as.character(credit_data$number_of_dependents))

credit_data$revolving_utilization <- as.numeric(as.character(credit_data$revolving_utilization))
credit_data$debt_ratio            <- as.numeric(as.character(credit_data$debt_ratio))
credit_data$monthly_income        <- as.numeric(as.character(credit_data$monthly_income))

# 4. Filling NA values with 0 so R keeps all rows
credit_data$monthly_income[is.na(credit_data$monthly_income)] <- 0
credit_data$number_of_dependents[is.na(credit_data$number_of_dependents)] <- 0

# 5. Splitting into 80/20 train/test sets
set.seed(123)
train_indices <- sample(seq_len(nrow(credit_data)), size = 0.80 * nrow(credit_data))

train_set <- credit_data[train_indices, ]
test_set  <- credit_data[-train_indices, ]

# 6. Fitting Logistic Regression Model
logit_model <- glm(
  serious_dlq_2yrs ~ revolving_utilization + age + 
    number_of_time_30_59_days_past_due + debt_ratio + 
    monthly_income + number_of_open_credit_lines + 
    number_of_times_90_days_late + number_real_estate_loans + 
    number_of_time_60_89_days_past_due + number_of_dependents + 
    is_income_missing + is_dependents_missing,
  data = train_set,
  family = binomial(link = "logit")
)

# 7. Displaying summary & Odds Ratios
summary(logit_model)
exp(coef(logit_model))

# 8. Predicting probabilities on the unseen test set
test_set$pred_prob <- predict(logit_model, newdata = test_set, type = "response")

# 9. Classifying default status using a 50% threshold
test_set$pred_class <- ifelse(test_set$pred_prob > 0.50, 1, 0)

# 10. Building Confusion Matrix
conf_matrix <- table(Actual = test_set$serious_dlq_2yrs, Predicted = test_set$pred_class)
print(conf_matrix)

# 11. Calculating Overall Accuracy
accuracy <- sum(diag(conf_matrix)) / sum(conf_matrix)
cat("Accuracy:", round(accuracy * 100, 2), "%\n")

# 12. Lowering threshold to 0.15 (15% risk threshold)
test_set$pred_class_15 <- ifelse(test_set$pred_prob > 0.15, 1, 0)

# 13. Updating Confusion Matrix
conf_matrix_15 <- table(Actual = test_set$serious_dlq_2yrs, Predicted = test_set$pred_class_15)
print(conf_matrix_15)

# 14. Recalculating Recall
recall_15 <- conf_matrix_15[2, 2] / sum(conf_matrix_15[2, ])
cat("Updated Sensitivity/Recall:", round(recall_15 * 100, 2), "%\n")

# 15. Installing pROC package if you don't have it
if(!require(pROC)) install.packages("pROC")
library(pROC)

# 16. Calculating ROC object
roc_score <- roc(test_set$serious_dlq_2yrs, test_set$pred_prob)

# 17. Plotting the ROC Curve
plot(roc_score, col = "blue", main = "ROC Curve - Logistic Regression")

# 18. Printing the AUC value
auc(roc_score)

library(dplyr)

# 19. Assigning Risk Tiers based on predicted probability cutoffs
test_set$risk_tier <- cut(
  test_set$pred_prob,
  breaks = c(-Inf, 0.10, 0.25, Inf),
  labels = c("Low Risk (<10%)", "Medium Risk (10-25%)", "High Risk (>25%)")
)

# 20. Calculating distribution and actual default rates per tier
tier_summary <- test_set %>%
  group_by(risk_tier) %>%
  summarise(
    Total_Applicants = n(),
    Actual_Defaults = sum(serious_dlq_2yrs),
    Default_Rate = paste0(round(mean(serious_dlq_2yrs) * 100, 2), "%")
  )

print(tier_summary)

# 21. Filling any remaining NAs in test_set with 0
test_set[is.na(test_set)] <- 0

# 22. Re-predicting probabilities
test_set$pred_prob <- predict(logit_model, newdata = test_set, type = "response")

# 23. Assigning Risk Tiers again
test_set$risk_tier <- cut(
  test_set$pred_prob,
  breaks = c(-Inf, 0.10, 0.25, Inf),
  labels = c("Low Risk (<10%)", "Medium Risk (10-25%)", "High Risk (>25%)")
)

# 24. Clean summary table
tier_summary <- test_set %>%
  group_by(risk_tier) %>%
  summarise(
    Total_Applicants = n(),
    Actual_Defaults = sum(serious_dlq_2yrs),
    Default_Rate = paste0(round(mean(serious_dlq_2yrs) * 100, 2), "%")
  )

print(tier_summary)

# 25. Saving these predicted probabilities and risk tiers to a CSV file
write.csv(test_set, "credit_risk_predictions.csv", row.names = FALSE)

# 26.Creating a visualization
library(ggplot2)

ggplot(tier_summary, aes(x = risk_tier, y = as.numeric(gsub("%", "", Default_Rate)), fill = risk_tier)) +
  geom_col(show.legend = FALSE) +
  geom_text(aes(label = Default_Rate), vjust = -0.5, fontface = "bold") +
  scale_fill_manual(values = c("seagreen", "orange", "firebrick")) +
  scale_y_continuous(limits = c(0, 60)) +  # Prevents top label truncation
  labs(
    title = "Default Rate Progression Across Risk Tiers",
    subtitle = "Validation on 20% Unseen Test Set (AUC = 0.8453)",
    x = "Assigned Risk Tier",
    y = "Actual Default Rate (%)"
  ) +
  theme_minimal()