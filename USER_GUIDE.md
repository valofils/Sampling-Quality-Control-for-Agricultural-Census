# USER GUIDE - Agricultural Census QC System

## Quick Start (5 minutes)

### For Field Supervisors
1. **Check daily dashboard**: Visit supervisor portal at 8am daily
2. **Review critical flags**: Address red-flag errors within 24 hours
3. **Send feedback to enumerators**: Use in-app messaging
4. **Track corrections**: Monitor when enumerators resolve issues

### For Data Managers
1. **Upload daily data**: Copy CsPro exports to `/data/raw/` folder
2. **Run QC checks**: Execute `anomaly_detection.R` 
3. **Review flagged issues**: Open `qc_flagged_issues.csv`
4. **Generate reports**: Use `qc_report_generator.R` for weekly summary

### For Enumerators
1. **Receive feedback**: Check phone/email for error notifications
2. **Review flagged household**: Identify the specific issue
3. **Correct data**: Update CsPro on your device
4. **Re-upload**: Submit corrected data

---

## 1. System Components

### 1.1 Data Collection (CsPro)
- **Hardware**: Android tablets with CsPro v7.3+
- **Questionnaire**: Automated range checks built-in
- **Backup**: Data synced to cloud every 2 hours
- **Identification**: Each enumerator has unique PIN; all edits logged

### 1.2 Data Server
- **Location**: Central data hub in Capital Region
- **Upload protocol**: CsPro → CSV export → Server
- **Frequency**: Daily uploads from field supervisors
- **Encryption**: All data encrypted in transit and at rest

### 1.3 QC System (R-based)
- **Language**: R 4.0+
- **Database**: CSV and SQLite databases
- **Processing**: Daily automated batch processing
- **Dashboards**: Shiny web app for real-time monitoring

### 1.4 Reporting
- **Dashboard**: Web-based supervisor portal
- **Reports**: Automated weekly HTML/PDF generation
- **Exports**: Excel files for advanced analysis

---

## 2. Step-by-Step Workflow

### For Field Supervisors

#### Step 1: Daily Data Collection
```
Morning:
├─ Collect tablets from 10-15 enumerators
├─ Dock to sync box (automatic Wi-Fi sync)
├─ Check "upload complete" confirmation
└─ Log submission time

Afternoon (by 5pm):
├─ Connect sync box to internet
├─ Initiate data upload to server
└─ Receive confirmation email
```

#### Step 2: Check Daily QC Dashboard
```
Next morning (8am):
├─ Login: supervisor.census.gov
├─ Username: [Your PIN]
├─ Select your district from dropdown
├─ Review "Critical Issues" tab
│  ├─ Red flags (must address today)
│  └─ Yellow flags (address this week)
└─ Open "Enumerator Performance" for ranking
```

#### Step 3: Act on Flagged Records
```
For each critical flag:
├─ Click "View Details"
├─ Read specific error (e.g., "Age conflict: 8-year-old reported married")
├─ Note household ID and enumerator
├─ Send message to enumerator:
│  ├─ Via WhatsApp (if enabled)
│  ├─ Via in-app message
│  └─ By phone (for critical issues)
├─ Request correction within 24 hours
└─ Track resolution status
```

#### Step 4: Schedule Revisits (if needed)
```
For records needing direct verification:
├─ Identify error type (e.g., missing GPS, inconsistent ages)
├─ Check "Revisit Priority" rank
├─ Plan revisit as part of regular field supervision
├─ Enumerator should:
│  ├─ Return to household
│  ├─ Clarify information
│  └─ Update CsPro data
└─ Upload corrected data within 48 hours
```

#### Step 5: Generate Weekly Report
```
Friday 5pm:
├─ Login to supervisor portal
├─ Click "Reports" → "Weekly Summary"
├─ Review 7-day trends
└─ Share with management/enumerators
```

---

### For Data Managers

#### Step 1: Configure System
```
Before fieldwork:
├─ Edit config.yml with:
│  ├─ Census parameters (provinces, dates)
│  ├─ Data validation rules
│  ├─ QC thresholds
│  └─ Report recipients
├─ Verify all data paths exist
└─ Test with sample data
```

#### Step 2: Run Sampling Design
```bash
# Generate stratified sample
cd 01_sampling_design/
stata -b do sampling_design.do

# Check output files:
# - sample_frame_selected.csv (5,000 households)
# - sample_allocation_summary.csv (breakdown by stratum)
```

#### Step 3: Upload Daily Data
```
Each day:
├─ Receive CSV exports from field supervisors
├─ Place in /data/raw/ folder
├─ Verify file naming: collected_data_YYYY-MM-DD.csv
└─ Keep master copy for backup
```

#### Step 4: Execute QC Checks
```r
# In R terminal:
source("anomaly_detection.R")

# Outputs generated:
# - qc_audit_report.txt (summary)
# - qc_flagged_issues.csv (detailed issues)
# - enumerator_performance.csv (rankings)
```

#### Step 5: Review Flagged Issues
```
Open qc_flagged_issues.csv:
├─ Columns:
│  ├─ row_id (record number)
│  ├─ household_id (identifier)
│  ├─ check_type (range, consistency, etc.)
│  ├─ severity (Critical, High, Medium, Low)
│  └─ details (specific issue description)
├─ Filter by severity
├─ Identify systemic issues (e.g., all errors from one enumerator)
└─ Plan targeted retraining if needed
```

#### Step 6: Generate Reports
```r
# Weekly QC report
source("qc_report_generator.R")
generate_weekly_qc_report(
  week_number = 5,
  output_format = "html"
)
# Output: qc_report_week05.html
```

#### Step 7: Archive & Document
```
At week end:
├─ Create backup: backup_week05.zip
├─ Archive reports to /archive/
├─ Document any issues/resolutions
└─ Update project log
```

---

### For Enumerators

#### Receiving Feedback

**Via SMS/WhatsApp**:
```
Example message from supervisor:

"Hi [Name], your HH ID 001234 has an issue:
Age conflict - Person age 8 reported as married. 
Please verify with respondent and update in CsPro.
Reply 'Done' when updated. Thank you!"
```

**Via CsPro App**:
- Open "Messages" tab
- New notification badge
- Read issue description
- Tap "View Household" to jump to record

#### Correcting Data

**In CsPro**:
1. Open affected household record
2. Navigate to flagged variable
3. Verify with respondent if needed
4. Update value
5. CsPro auto-checks; should clear error
6. Save changes
7. Upload next sync

**For missing data**:
1. If household member has relocated → record new contact
2. If information forgotten → revisit and confirm
3. If genuinely missing → document reason and leave blank

#### Performance Tracking

**View your score**:
1. Ask supervisor for your enumerator code
2. In CsPro app: Tap "Performance" (if enabled)
3. See your:
   - Records completed
   - Error rate
   - Performance rating
   - Comparison to team average

---

## 3. Common Issues & Solutions

### Issue: "Age cannot be 8 for marital status 'Married'"

**Cause**: Data entry or interviewing error

**Solution**:
1. Review original filled form/notes
2. Visit household and re-ask
3. Update with correct information
4. If respondent insists → document discrepancy in notes

**Examples**:
- If age is wrong → change age
- If marital status is wrong → correct status
- If both seem right → may be young/early marriage (valid in some contexts)

---

### Issue: "Land area cannot be zero if crops are planted"

**Cause**: Household uses rented/borrowed land, or data entry error

**Solution**:
1. Ask household: Do you own/rent/borrow land for crops?
2. If yes → update land area to actual amount
3. If rented/borrowed but unknown size → ask best estimate (0.25ha, 0.5ha, etc.)
4. If crops are in someone else's land → you may have wrong household

---

### Issue: "Duplicate household ID found"

**Cause**: Same household surveyed twice, or ID entry error

**Solution**:
1. Check: Did you accidentally visit same household twice?
2. Check: Is the ID typed correctly both times?
3. Ask supervisor:
   - If legitimate reason (household revisit) → mark one as "revisit"
   - If duplicate error → delete one, keep best quality record
4. **DO NOT submit until resolved**

---

### Issue: "GPS coordinates are outside district bounds"

**Cause**: GPS error, wrong district selected, or household location truly different

**Solution**:
1. In CsPro, view the GPS coordinates
2. Retake GPS reading at household location
3. Verify district is correct (check with respondent)
4. If GPS persists as error but seems correct → note in comments and ask supervisor

---

## 4. Dashboard Guide

### Accessing the Supervisor Dashboard

**URL**: `https://supervisor.census.gov`

**Login**: 
- Username: Your supervisor ID (e.g., SUP001)
- Password: Your PIN (4 digits)
- MFA: Confirm via SMS if enabled

### Main Tabs

#### 1. **Critical Issues** (Red Flag Priority)
```
Shows today's records requiring immediate action
├─ Household ID
├─ Enumerator name
├─ Error type (range, duplicate, GPS, etc.)
├─ Status (flagged, acknowledged, corrected, verified)
└─ Actions: [View] [Message Enumerator] [Schedule Revisit]
```

**Action**: Every red-flagged record needs action within 24 hours

#### 2. **Data Summary**
```
Daily/Weekly statistics
├─ Records submitted today: 247
├─ Error rate: 1.8% (target: <2%)
├─ Completeness: 98.2% (target: >98%)
├─ Coverage: 94% (target: >90%)
└─ Trend chart (last 7 days)
```

#### 3. **Enumerator Performance**
```
Ranking by accuracy
├─ Rank / Name / Error Rate / Rating / Status
├─ 1 / John K. / 0.5% / Excellent / ✓
├─ 2 / Mary T. / 1.2% / Good / ✓
├─ 3 / Ahmed S. / 2.1% / Acceptable / ✓
├─ 4 / Lisa M. / 3.4% / Poor / ⚠ Retraining
└─ [Export as CSV]
```

**Green**: Performing well  
**Yellow**: Needs monitoring  
**Red**: Requires action

#### 4. **Coverage Map**
```
Geographic visualization
├─ Map of your district with sampled household locations
├─ Green pin: Successfully surveyed
├─ Yellow pin: Survey in progress
├─ Red pin: Not yet contacted
├─ Gray pin: Refusal/unable to complete
└─ Helps identify geographic gaps
```

#### 5. **Flagged Issues**
```
Detailed issue log
├─ Filter by: Date / Enumerator / Severity / Issue Type
├─ Display columns:
│  ├─ Issue ID
│  ├─ Household ID
│  ├─ Enumerator
│  ├─ Type (Range/Logical/Missing/Duplicate)
│  ├─ Severity (Critical/High/Medium/Low)
│  ├─ Details
│  └─ Status
└─ [Resolve] [Notes] [Reassign]
```

---

## 5. Report Types & Interpretation

### Daily Exception Report (Email)
```
Received every morning with:
├─ Yesterday's critical flags (need today's action)
├─ New high-severity issues
└─ Summary metrics vs. targets
```

**Action**: Review before 10am; send feedback to enumerators

### Weekly QC Summary (Friday)
```
Comprehensive review of 7-day period
├─ Executive summary (key metrics vs targets)
├─ Trend analysis (improvement/deterioration)
├─ Top 10 most common errors
├─ Enumerator rankings
├─ Geographic coverage maps
└─ Recommendations for improvement
```

**Action**: Review with management; share insights with team

### Monthly Quality Review (Internal)
```
Strategic overview for management
├─ Overall data quality index (DQI)
├─ Comparison to previous months
├─ Forecasted final quality
├─ Resource implications
└─ Recommendations for fieldwork adjustment
```

---

## 6. Troubleshooting

### Problem: Can't access dashboard
**Solution**:
- Verify internet connection
- Check username/PIN (case-sensitive)
- Clear browser cache (Ctrl+Shift+Del)
- Contact IT: qc-support@census.gov

### Problem: Data not uploading from tablet
**Solution**:
- Ensure Wi-Fi connected to sync box
- Check battery level (≥20%)
- Restart CsPro app
- Verify "auto-sync" is ON in settings
- Contact supervisor if persistent

### Problem: QC reports not generating
**Solution**:
- Verify data file in `/data/raw/` is present
- Check file naming is exact: `collected_data.csv`
- Run R script from project directory: `setwd("~/agcensus-qc")`
- Check error message in R console

---

## 7. Contact & Support

### Help Desk
**Email**: qc-support@census.gov  
**Phone**: +1-XXX-CENSUS-1  
**Hours**: 7am-7pm daily during fieldwork  

### For Different Issues

| Issue | Contact | Channel |
|-------|---------|---------|
| Dashboard access | IT Support | Email / Phone |
| QC rule questions | Data Manager | Email / WhatsApp |
| Fieldwork logistics | Supervisor | Direct / Phone |
| Data quality concerns | QC Manager | Email / Meeting |

---

## Glossary

- **Stratum**: A group of similar households (e.g., small farms)
- **Sampling weight**: Factor that inflates sample to population estimates
- **Anomaly**: Data point that doesn't match expected pattern
- **Enumerator**: Field worker who collects data
- **Revisit**: Return to household for data verification/correction
- **DQI**: Data Quality Index (0-100 score)
- **DEFF**: Design Effect (cluster sampling factor)

---

**Last Updated**: May 2024  
**Version**: 1.0

