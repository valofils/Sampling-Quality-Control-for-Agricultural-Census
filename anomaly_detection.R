#!/usr/bin/env Rscript
#==============================================================================
# AUTOMATED ANOMALY DETECTION & QUALITY CONTROL
# National Agricultural Census - Real-Time Data Auditing
#==============================================================================
# Purpose:  Detect anomalies, logical inconsistencies, and data quality issues
# Author:   Data Quality Team
# Date:     2024
#==============================================================================

library(tidyverse)
library(data.table)
library(readxl)
library(lubridate)
library(stringdist)

# Configuration
source("config.R")

#==============================================================================
# 1. DATA IMPORT & PREPARATION
#==============================================================================

load_and_prepare_data <- function(filepath) {
  cat("Loading data from:", filepath, "\n")
  
  if (grepl("\\.csv$", filepath, ignore.case = TRUE)) {
    data <- fread(filepath, stringsAsFactors = FALSE)
  } else if (grepl("\\.xlsx$", filepath, ignore.case = TRUE)) {
    data <- read_excel(filepath)
    data <- as.data.table(data)
  } else {
    stop("Unsupported file format")
  }
  
  # Standardize column names
  setnames(data, tolower(gsub(" ", "_", names(data))))
  
  # Parse dates
  date_cols <- grep("date|interview|survey", names(data), value = TRUE)
  for (col in date_cols) {
    data[[col]] <- suppressWarnings(as.Date(data[[col]]))
  }
  
  cat("Data loaded:", nrow(data), "records\n")
  return(data)
}

#==============================================================================
# 2. RANGE CHECK - NUMERIC VARIABLES
#==============================================================================

check_ranges <- function(data, rules) {
  # rules: data.frame with columns: variable, min_val, max_val, severity
  
  cat("\nRunning RANGE CHECKS...\n")
  issues <- data.table()
  
  for (i in seq_len(nrow(rules))) {
    var_name <- rules$variable[i]
    min_val <- rules$min_val[i]
    max_val <- rules$max_val[i]
    severity <- rules$severity[i]
    
    if (!(var_name %in% names(data))) next
    
    # Out of range check
    out_of_range <- which(
      !is.na(data[[var_name]]) & 
      (data[[var_name]] < min_val | data[[var_name]] > max_val)
    )
    
    if (length(out_of_range) > 0) {
      new_issues <- data.table(
        row_id = out_of_range,
        household_id = data$household_id[out_of_range],
        enumerator_id = data$enumerator_id[out_of_range],
        check_type = "Range Check",
        variable = var_name,
        value = data[[var_name]][out_of_range],
        expected_range = paste0("[", min_val, ", ", max_val, "]"),
        severity = severity,
        flag_date = Sys.Date()
      )
      
      issues <- rbind(issues, new_issues)
    }
  }
  
  cat("Range violations found:", nrow(issues), "\n")
  return(issues)
}

#==============================================================================
# 3. LOGICAL CONSISTENCY CHECKS
#==============================================================================

check_logical_consistency <- function(data) {
  cat("\nRunning LOGICAL CONSISTENCY CHECKS...\n")
  issues <- data.table()
  
  # Age vs. Marital Status
  if (all(c("age", "marital_status") %in% names(data))) {
    invalid <- which(
      data$age < 15 & data$marital_status %in% c("Married", "Divorced", "Widowed")
    )
    if (length(invalid) > 0) {
      issues <- rbind(issues, data.table(
        row_id = invalid,
        household_id = data$household_id[invalid],
        enumerator_id = data$enumerator_id[invalid],
        check_type = "Logical Consistency",
        variable = "age_vs_marital_status",
        value = paste0("Age=", data$age[invalid], ", Status=", data$marital_status[invalid]),
        expected = "Age >= 15 for married/divorced/widowed",
        severity = "High",
        flag_date = Sys.Date()
      ))
    }
  }
  
  # Household size vs. members reported
  if (all(c("hh_size", "members_listed") %in% names(data))) {
    invalid <- which(
      data$hh_size != data$members_listed
    )
    if (length(invalid) > 0) {
      issues <- rbind(issues, data.table(
        row_id = invalid,
        household_id = data$household_id[invalid],
        enumerator_id = data$enumerator_id[invalid],
        check_type = "Logical Consistency",
        variable = "hh_size_vs_members",
        value = paste0("Size=", data$hh_size[invalid], ", Members=", data$members_listed[invalid]),
        expected = "Household size equals number of members listed",
        severity = "High",
        flag_date = Sys.Date()
      ))
    }
  }
  
  # Land area vs. crops planted
  if (all(c("land_area", "crops_planted") %in% names(data))) {
    invalid <- which(
      data$land_area > 0 & data$crops_planted == 0
    )
    if (length(invalid) > 0) {
      issues <- rbind(issues, data.table(
        row_id = invalid,
        household_id = data$household_id[invalid],
        enumerator_id = data$enumerator_id[invalid],
        check_type = "Logical Consistency",
        variable = "land_crops_mismatch",
        value = paste0("Land=", data$land_area[invalid], "ha, Crops=0"),
        expected = "If land area > 0, should have crops planted",
        severity = "Medium",
        flag_date = Sys.Date()
      ))
    }
  }
  
  cat("Logical consistency violations:", nrow(issues), "\n")
  return(issues)
}

#==============================================================================
# 4. DUPLICATE DETECTION
#==============================================================================

check_duplicates <- function(data) {
  cat("\nRunning DUPLICATE CHECKS...\n")
  issues <- data.table()
  
  # Check for exact duplicate records
  if (nrow(data) != nrow(unique(data))) {
    dup_rows <- which(duplicated(data, fromLast = FALSE) | 
                      duplicated(data, fromLast = TRUE))
    
    if (length(dup_rows) > 0) {
      issues <- rbind(issues, data.table(
        row_id = dup_rows,
        household_id = data$household_id[dup_rows],
        enumerator_id = data$enumerator_id[dup_rows],
        check_type = "Duplicate Record",
        variable = "all_fields",
        value = "Exact duplicate",
        expected = "Unique records",
        severity = "Critical",
        flag_date = Sys.Date()
      ))
    }
  }
  
  # Check for duplicate household IDs
  if ("household_id" %in% names(data)) {
    dup_hh <- data[, .N, by = household_id][N > 1, household_id]
    if (length(dup_hh) > 0) {
      dup_rows <- which(data$household_id %in% dup_hh)
      issues <- rbind(issues, data.table(
        row_id = dup_rows,
        household_id = data$household_id[dup_rows],
        enumerator_id = data$enumerator_id[dup_rows],
        check_type = "Duplicate ID",
        variable = "household_id",
        value = data$household_id[dup_rows],
        expected = "Unique household IDs",
        severity = "Critical",
        flag_date = Sys.Date()
      ))
    }
  }
  
  cat("Duplicate violations:", nrow(issues), "\n")
  return(issues)
}

#==============================================================================
# 5. COMPLETENESS CHECK
#==============================================================================

check_completeness <- function(data, required_fields) {
  cat("\nRunning COMPLETENESS CHECKS...\n")
  issues <- data.table()
  
  for (field in required_fields) {
    if (!(field %in% names(data))) next
    
    missing_rows <- which(is.na(data[[field]]) | data[[field]] == "")
    
    if (length(missing_rows) > 0) {
      issues <- rbind(issues, data.table(
        row_id = missing_rows,
        household_id = data$household_id[missing_rows],
        enumerator_id = data$enumerator_id[missing_rows],
        check_type = "Missing Value",
        variable = field,
        value = "Missing/Blank",
        expected = "Non-empty value required",
        severity = "High",
        flag_date = Sys.Date()
      ))
    }
  }
  
  cat("Missing value violations:", nrow(issues), "\n")
  return(issues)
}

#==============================================================================
# 6. ENUMERATOR PERFORMANCE SCORING
#==============================================================================

score_enumerators <- function(data, all_issues) {
  cat("\nCalculating ENUMERATOR PERFORMANCE SCORES...\n")
  
  # Count issues by enumerator
  enumerator_issues <- all_issues[, .N, by = enumerator_id][order(-N)]
  
  # Count records by enumerator
  enumerator_records <- data[, .N, by = enumerator_id]
  
  # Calculate error rate
  performance <- merge(
    enumerator_records[, .(enumerator_id, records = N)],
    enumerator_issues[, .(enumerator_id, issues = N)],
    by = "enumerator_id",
    all = TRUE
  )
  
  performance[is.na(issues), issues := 0]
  performance[, error_rate := 100 * issues / records]
  performance[, performance_score := 100 - pmin(error_rate, 100)]
  performance[, rating := ifelse(
    performance_score >= 95, "Excellent",
    ifelse(performance_score >= 90, "Good",
    ifelse(performance_score >= 85, "Acceptable",
    ifelse(performance_score >= 80, "Poor", "Critical")))
  )]
  
  setorder(performance, -performance_score)
  
  cat("Enumerator Performance Summary:\n")
  print(performance)
  
  return(performance)
}

#==============================================================================
# 7. GENERATE QC REPORT
#==============================================================================

generate_qc_report <- function(data, all_issues, enumerator_performance, output_file) {
  cat("\nGenerating QC REPORT...\n")
  
  # Summary statistics
  total_records <- nrow(data)
  total_issues <- nrow(all_issues)
  error_rate <- 100 * total_issues / total_records
  
  # Issues by severity
  severity_summary <- all_issues[, .N, by = severity][order(-N)]
  
  # Issues by type
  type_summary <- all_issues[, .N, by = check_type][order(-N)]
  
  # Write report
  report <- sprintf("
================================================================================
AGRICULTURAL CENSUS - QUALITY CONTROL AUDIT REPORT
================================================================================
Report Date: %s
Data Period: %s to %s

EXECUTIVE SUMMARY
================================================================================
Total Records Processed:        %d
Total Issues Found:             %d
Overall Error Rate:             %.2f%%
Data Completeness:              %.2f%%

SEVERITY BREAKDOWN
================================================================================
", 
    Sys.Date(),
    min(all_issues$flag_date, na.rm = TRUE),
    max(all_issues$flag_date, na.rm = TRUE),
    total_records,
    total_issues,
    error_rate,
    100 - error_rate
  )
  
  for (i in seq_len(nrow(severity_summary))) {
    report <- paste0(report, sprintf(
      "%s:                    %d\n",
      severity_summary$severity[i],
      severity_summary$N[i]
    ))
  }
  
  report <- paste0(report, sprintf("
ISSUES BY CHECK TYPE
================================================================================
"))
  
  for (i in seq_len(nrow(type_summary))) {
    report <- paste0(report, sprintf(
      "%s:        %d\n",
      type_summary$check_type[i],
      type_summary$N[i]
    ))
  }
  
  report <- paste0(report, sprintf("
TOP 10 ENUMERATORS (HIGHEST ERROR RATES)
================================================================================
"))
  
  for (i in seq_len(min(10, nrow(enumerator_performance)))) {
    report <- paste0(report, sprintf(
      "%s: %d issues / %.2f%% error rate [%s]\n",
      enumerator_performance$enumerator_id[i],
      enumerator_performance$issues[i],
      enumerator_performance$error_rate[i],
      enumerator_performance$rating[i]
    ))
  }
  
  # Write to file
  writeLines(report, output_file)
  cat("Report saved to:", output_file, "\n")
  
  return(report)
}

#==============================================================================
# 8. MAIN EXECUTION
#==============================================================================

main <- function() {
  cat("\n")
  cat(strrep("=", 80), "\n")
  cat("AUTOMATED QUALITY CONTROL SYSTEM - National Agricultural Census\n")
  cat(strrep("=", 80), "\n")
  
  # Load data
  data <- load_and_prepare_data("collected_data.csv")
  
  # Load validation rules
  range_rules <- fread("outlier_rules.csv")
  required_fields <- c("household_id", "enumerator_id", "province", "interview_date")
  
  # Run all checks
  all_issues <- data.table()
  
  all_issues <- rbind(all_issues, check_ranges(data, range_rules))
  all_issues <- rbind(all_issues, check_logical_consistency(data))
  all_issues <- rbind(all_issues, check_duplicates(data))
  all_issues <- rbind(all_issues, check_completeness(data, required_fields))
  
  # Score enumerators
  enumerator_perf <- score_enumerators(data, all_issues)
  
  # Generate report
  generate_qc_report(data, all_issues, enumerator_perf, "qc_audit_report.txt")
  
  # Export issues
  fwrite(all_issues, "qc_flagged_issues.csv")
  fwrite(enumerator_perf, "enumerator_performance.csv")
  
  cat("\n")
  cat(strrep("=", 80), "\n")
  cat("QC AUDIT COMPLETE\n")
  cat("Files generated:\n")
  cat("  - qc_audit_report.txt\n")
  cat("  - qc_flagged_issues.csv\n")
  cat("  - enumerator_performance.csv\n")
  cat(strrep("=", 80), "\n\n")
}

# Run
if (!interactive()) {
  main()
}
