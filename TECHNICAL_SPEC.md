# TECHNICAL SPECIFICATION
## Multi-Stage Stratified Sampling & QC System - National Agricultural Census

---

## 1. System Architecture

### High-Level Overview
```
┌─────────────────────────────────────────────────────────┐
│                   DATA COLLECTION                       │
│  CsPro (Tablets) → CSV Export → Data Server             │
└────────────┬────────────────────────────────────────────┘
             │
             ↓
┌─────────────────────────────────────────────────────────┐
│              QUALITY CONTROL ENGINE                     │
│  ┌──────────────────────────────────────────────────┐  │
│  │ Automated QC Checks (R)                          │  │
│  │  • Range validation                              │  │
│  │  • Logical consistency                           │  │
│  │  • Completeness monitoring                       │  │
│  │  • Anomaly detection                             │  │
│  │  • Duplicate checking                            │  │
│  │  • Enumerator performance scoring                │  │
│  └──────────────────────────────────────────────────┘  │
└────────────┬────────────────────────────────────────────┘
             │
             ├─→ Flagged Issues Database
             ├─→ Performance Metrics
             └─→ QC Reports
             │
             ↓
┌─────────────────────────────────────────────────────────┐
│            REPORTING & DASHBOARDS                       │
│  • Supervisor Web Portal (Shiny)                        │
│  • Weekly QC Reports (HTML/PDF)                         │
│  • Excel Exports                                        │
└─────────────────────────────────────────────────────────┘
```

### Component Stack

| Layer | Technology | Purpose |
|-------|-----------|---------|
| **Data Collection** | CsPro 7.3+ | Mobile questionnaire |
| **Data Storage** | CSV + SQLite | Raw and processed data |
| **QC Processing** | R 4.0+ | Data validation & analysis |
| **Reporting** | Shiny | Web-based dashboards |
| **Visualization** | ggplot2 | Charts and maps |
| **Configuration** | YAML | System parameters |
| **Version Control** | Git | Code and documentation |

---

## 2. Data Specifications

### 2.1 Data Structure

#### Household Record Format
```
Field                  Type      Length  Format           Validation
─────────────────────────────────────────────────────────────────────
household_id          String    20      HH[YYYYMM]-[####] Unique, Required
province              String    20      [Province name]   Must be in list
district              Integer   3       [001-099]         ≥1
stratum               Integer   1       [1-4]             ∈ {1,2,3,4}
enumerator_id         String    10      EN[####]          Required
interview_date        Date              YYYY-MM-DD        Within survey period
respondent_name       String    50                        Non-empty
respondent_age        Integer   3       [0-120]           Range check
marital_status        Categorical 20    [5 categories]    Consistency check
hh_size              Integer   2        [1-20]            Consistency check
land_area            Numeric   6,2      hectares          [0-500]
crops_planted        Integer   2        count             [0-15]
gps_latitude         Numeric   8,6      degrees           [-90, 90]
gps_longitude        Numeric   9,6      degrees           [-180, 180]
interview_duration_minutes Integer 3    minutes           [10, 120]
```

#### Data Quality Fields (Generated)
```
total_errors         Integer           Count of errors
data_quality_score   Numeric (0-100)   Quality index
needs_review         Boolean           True/False
qc_flag_date         Date              When flagged
qc_resolution_status String            [Flagged, In Progress, Resolved]
```

### 2.2 File Formats

#### Input Files
- **Collected Data**: CSV format (UTF-8 encoding)
  - One row per household
  - Column headers in row 1
  - Date format: YYYY-MM-DD
  - Numeric decimals: periods (.)
  - Separator: comma

- **Population Frame**: CSV format
  - Required: household_id, province, land_area, crops
  - Used for sampling design
  - Updated before each enumeration

- **Validation Rules**: CSV format
  - Columns: variable, min_val, max_val, severity, description
  - One rule per row

#### Output Files
- **QC Reports**: HTML, PDF, CSV
- **Flagged Issues**: CSV with full detail columns
- **Performance Metrics**: CSV with enumerator scores
- **Audit Logs**: CSV with timestamp and actions
- **Data Exports**: CSV/Stata DTA/R RDS formats

### 2.3 Data Quality Standards

#### Completeness
- **Required fields**: 100% (no missing values allowed)
- **Recommended fields**: 95%+ (minor fields may be missing)
- **Overall**: 98%+ completeness before final processing

#### Accuracy
- **Consistency**: 98%+ pass logical consistency checks
- **Range validity**: 99%+ within acceptable ranges
- **Duplicate-free**: 100% unique household IDs

#### Timeliness
- **Daily processing**: <2 hours from upload
- **Report generation**: <24 hours from data collection
- **Feedback delivery**: <24 hours from detection

---

## 3. Quality Control Checks

### 3.1 Check Categories

#### Range Checks (Numeric Validation)
```r
# Implementation
range_check <- function(data, var, min, max) {
  invalid <- which(!is.na(data[[var]]) & 
                   (data[[var]] < min | data[[var]] > max))
  return(invalid)
}

# Example
age_errors <- range_check(data, "respondent_age", 0, 120)
```

**Processing**:
- Vectorized R operations
- Executed in <100ms for 5000 records
- Severity assigned per rule

#### Logical Consistency Checks
```r
# Example: Age vs Marital Status
consistency_check <- function(data) {
  invalid <- which(
    data$respondent_age < 15 & 
    data$marital_status %in% c("Married", "Divorced", "Widowed")
  )
  return(invalid)
}
```

**Processing**:
- Boolean vector operations
- Field-by-field validation
- Automated feedback generation

#### Completeness Checks
```r
completeness_check <- function(data, required_fields) {
  missing_by_field <- colSums(is.na(data[, ..required_fields]))
  missing_by_record <- rowSums(is.na(data[, ..required_fields]))
  return(list(by_field = missing_by_field, 
              by_record = missing_by_record))
}
```

#### Duplicate Detection
```r
duplicate_check <- function(data) {
  # Exact duplicates
  exact_dups <- duplicated(data) | duplicated(data, fromLast=TRUE)
  
  # ID duplicates
  id_dups <- data[, .N, by=household_id][N > 1, household_id]
  
  return(list(exact = exact_dups, id = id_dups))
}
```

#### Outlier Detection
```r
outlier_check <- function(data, var, method="iqr") {
  if (method == "iqr") {
    Q1 <- quantile(data[[var]], 0.25, na.rm=TRUE)
    Q3 <- quantile(data[[var]], 0.75, na.rm=TRUE)
    IQR <- Q3 - Q1
    lower <- Q1 - 1.5 * IQR
    upper <- Q3 + 1.5 * IQR
    outliers <- which(data[[var]] < lower | data[[var]] > upper)
  }
  return(outliers)
}
```

### 3.2 Processing Pipeline

```
Raw Data Input
    ↓
    [Parse & standardize formats]
    ↓
    [Execute all range checks] → Flag violations
    ↓
    [Execute consistency checks] → Flag violations
    ↓
    [Check completeness] → Flag missing values
    ↓
    [Detect duplicates] → Flag duplicates
    ↓
    [Calculate outliers] → Flag anomalies
    ↓
    [Score enumerators] → Rank performance
    ↓
    [Generate reports] → HTML/CSV outputs
    ↓
    [Update dashboards] → Shiny app refresh
```

**Execution Time**: ~15-30 seconds for 5000 records (all checks)

### 3.3 Error Classification

#### Severity Levels
| Level | Impact | Auto-Flag? | Action Timeline |
|-------|--------|-----------|-----------------|
| CRITICAL | Data unusable | Yes (immediate) | <24 hours |
| HIGH | Significant error | Yes | <48 hours |
| MEDIUM | Minor issue | If >1% prevalence | <1 week |
| LOW | Information only | No | Weekly review |

#### Error Types by Severity
- **CRITICAL**: Duplicates, GPS invalid, impossible values
- **HIGH**: Range violations, logical inconsistencies, missing ID
- **MEDIUM**: Outliers, minor completeness, timing anomalies
- **LOW**: Unusual patterns, informational flags

---

## 4. Database Schema

### 4.1 Main Tables

#### Table: households
```sql
CREATE TABLE households (
  hh_id INTEGER PRIMARY KEY,
  household_id TEXT UNIQUE NOT NULL,
  province TEXT NOT NULL,
  district INTEGER NOT NULL,
  stratum INTEGER NOT NULL,
  enumerator_id TEXT NOT NULL,
  interview_date DATE NOT NULL,
  respondent_age INTEGER,
  hh_size INTEGER,
  land_area NUMERIC,
  crops_planted INTEGER,
  gps_latitude NUMERIC,
  gps_longitude NUMERIC,
  interview_duration INTEGER,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_household_id ON households(household_id);
CREATE INDEX idx_enumerator ON households(enumerator_id);
CREATE INDEX idx_province ON households(province);
CREATE INDEX idx_date ON households(interview_date);
```

#### Table: qc_issues
```sql
CREATE TABLE qc_issues (
  issue_id INTEGER PRIMARY KEY,
  household_id TEXT NOT NULL,
  check_type TEXT NOT NULL,
  variable TEXT,
  value TEXT,
  expected TEXT,
  severity TEXT NOT NULL,
  status TEXT DEFAULT 'Flagged',
  flagged_date DATE NOT NULL,
  resolution_date DATE,
  notes TEXT,
  FOREIGN KEY(household_id) REFERENCES households(household_id)
);

CREATE INDEX idx_status ON qc_issues(status);
CREATE INDEX idx_severity ON qc_issues(severity);
CREATE INDEX idx_check_type ON qc_issues(check_type);
```

#### Table: enumerator_performance
```sql
CREATE TABLE enumerator_performance (
  perf_id INTEGER PRIMARY KEY,
  enumerator_id TEXT UNIQUE NOT NULL,
  records_completed INTEGER,
  records_with_errors INTEGER,
  error_rate NUMERIC,
  performance_score NUMERIC,
  rating TEXT,
  last_updated DATE,
  FOREIGN KEY(enumerator_id) REFERENCES households(enumerator_id)
);
```

### 4.2 Data Access Patterns

#### Query: Issues by Enumerator
```sql
SELECT 
  h.enumerator_id,
  COUNT(*) as error_count,
  ROUND(100.0 * COUNT(*) / 
    (SELECT COUNT(*) FROM households WHERE enumerator_id = h.enumerator_id), 2) 
  as error_rate
FROM qc_issues q
JOIN households h ON q.household_id = h.household_id
WHERE q.status = 'Flagged'
GROUP BY h.enumerator_id
ORDER BY error_rate DESC;
```

#### Query: Critical Issues Today
```sql
SELECT 
  household_id,
  check_type,
  severity,
  variable,
  details
FROM qc_issues
WHERE severity = 'CRITICAL' 
  AND DATE(flagged_date) = CURRENT_DATE
  AND status = 'Flagged'
ORDER BY flagged_date DESC;
```

---

## 5. API Specifications

### 5.1 R Function APIs

#### Main QC Function
```r
run_qc_checks(
  data_path,           # Path to CSV file
  rules_path,          # Path to validation rules
  required_fields,     # Vector of required field names
  output_dir,          # Where to save results
  verbose = TRUE       # Print progress messages
)
```

#### Sampling Design Function
```r
generate_stratified_sample(
  population_data,       # Data frame with frame data
  provinces = 12,        # Number of strata
  sample_size = 5000,    # Target sample size
  allocation_method = "neyman",  # "neyman" or "proportional"
  stratum_var = "land_area",     # Variable for stratification
  min_stratum = 5        # Minimum per stratum
)
```

### 5.2 Shiny Dashboard Endpoints

```
GET  /supervisor/login           # Authentication page
POST /supervisor/authenticate    # Login processing
GET  /supervisor/dashboard       # Main dashboard
GET  /supervisor/critical_issues # Critical flags view
GET  /supervisor/enumerators     # Performance ranking
GET  /supervisor/coverage_map    # Geographic map
GET  /api/daily_summary          # JSON data endpoint
POST /supervisor/message         # Send enumerator feedback
```

---

## 6. Performance & Scalability

### 6.1 System Performance

| Operation | 5,000 records | 50,000 records | Time Limit |
|-----------|--------------|----------------|-----------|
| Data load | <1s | <2s | 10s |
| Range checks | <1s | <5s | 30s |
| Consistency checks | <2s | <10s | 30s |
| Duplicate detection | <1s | <3s | 30s |
| Full audit | <10s | <30s | 60s |
| Report generation | <5s | <15s | 60s |
| Dashboard render | <2s | <5s | 10s |

### 6.2 Memory Requirements

- **Data load (5000 records)**: ~50MB
- **QC processing**: ~200MB
- **Full system operation**: 500MB-1GB
- **Recommended RAM**: 8GB minimum, 16GB ideal

### 6.3 Optimization Strategies

- **Vectorized operations** (no loops in R)
- **Data.table library** for fast subsetting
- **Parallel processing** for independent checks (if needed)
- **Caching** of computed metrics
- **Lazy loading** of dashboards (load data on demand)

---

## 7. Security & Access Control

### 7.1 Data Security

- **Encryption**: Data encrypted at rest (AES-256)
- **Transport**: HTTPS/TLS for all data transmission
- **Access Control**: Role-based (Enumerator, Supervisor, Manager, Admin)
- **Audit Logs**: All access tracked with timestamp and user

### 7.2 Authentication

- **Method**: Username + PIN (4 digits) + optional SMS MFA
- **Session**: 8-hour session timeout
- **Passwords**: Hashed with bcrypt

### 7.3 Data Privacy

- **Household Data**: Restricted to assigned supervisors/managers
- **Personal Information**: Not displayed in dashboards
- **Exports**: Anonymized identifiers for external reports
- **Retention**: Data archived after 5 years

---

## 8. Deployment & Operations

### 8.1 Deployment Architecture

```
Production Server
├─ RStudio Server (R/Shiny runtime)
├─ Data Directory
│  ├─ Raw data: /data/raw/
│  ├─ Processed: /data/processed/
│  └─ Archive: /data/archive/
├─ Scripts Directory
│  ├─ QC scripts
│  ├─ Sampling scripts
│  └─ Reporting scripts
├─ Logs Directory
│  ├─ Processing logs
│  ├─ Error logs
│  └─ Access logs
└─ Database
   └─ SQLite (qc_system.db)
```

### 8.2 Daily Operations Checklist

```
Morning (8am):
□ Check data upload from previous day
□ Review critical issues flagged
□ Confirm all checks completed successfully
□ Dashboard accessible to supervisors

Afternoon (5pm):
□ Monitor daily submissions
□ Check system performance/errors
□ Prepare weekly report if needed

End of Day:
□ Archive processed data
□ Backup database
□ Generate daily summary email
```

### 8.3 System Maintenance

- **Weekly**: Data backups, log rotation
- **Monthly**: Performance review, rule refinement
- **Quarterly**: System audit, capacity planning
- **Annual**: Full system review and updates

---

## 9. Troubleshooting & Support

### Common Issues

| Issue | Cause | Solution |
|-------|-------|----------|
| Dashboard timeout | Large dataset query | Optimize SQL query, cache results |
| R memory error | Too many objects | Clear memory, restart R session |
| Data not uploading | File format error | Verify CSV encoding and format |
| Missing GPS data | Device not enabled | Verify GPS settings in CsPro |

### Support Resources

- Error logs: `/logs/error_log_YYYY-MM-DD.txt`
- System status: Dashboard "System Health" tab
- Documentation: `/documentation/` directory
- Contact: qc-support@census.gov

---

## 10. Version Control & Updates

### Current Version
- **Version**: 1.0.0 (Production)
- **Release Date**: May 2024
- **Status**: Stable

### Update Procedure
1. Test in staging environment
2. Create branch: `feature/upgrade-vX.X.X`
3. Merge to main after approval
4. Deploy during low-usage period
5. Document changes in CHANGELOG.md

---

**Document Version**: 1.0  
**Last Updated**: May 2024  
**Next Review**: May 2025

