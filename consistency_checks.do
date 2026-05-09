/*==============================================================================
CONSISTENCY CHECKS & DATA VALIDATION - AGRICULTURAL CENSUS
==============================================================================
Purpose:  Perform detailed consistency checks on collected data
Author:   Data Quality Team
Date:     2024
==============================================================================*/

clear all
set max_memory 4g

* ============================================================================
* LOAD COLLECTED DATA
* ============================================================================

insheet using "collected_data.csv", clear
describe

* ============================================================================
* 1. MISSING VALUE CHECKS
* ============================================================================

gen missing_count = 0

* Count missing values across critical fields
foreach var of varlist household_id enumerator_id province district ///
    interview_date respondent_age hh_size land_area crops_planted {
    replace missing_count = missing_count + 1 if missing(`var')
}

tab missing_count
list household_id if missing_count > 2, noobs

* ============================================================================
* 2. AGE VALIDATION
* ============================================================================

* Check age range
gen age_error = 0
replace age_error = 1 if respondent_age < 0 | respondent_age > 120
tab age_error

* Age vs. marital status consistency
gen age_marital_error = 0
replace age_marital_error = 1 if respondent_age < 15 & ///
    inlist(marital_status, "Married", "Divorced", "Widowed")
tab age_marital_error

* ============================================================================
* 3. HOUSEHOLD COMPOSITION CHECKS
* ============================================================================

* Household size consistency
gen hh_size_error = 0
replace hh_size_error = 1 if hh_size != hh_members_listed
tab hh_size_error

* Age of household head vs. member ages
gen head_age_error = 0
replace head_age_error = 1 if hh_head_age < youngest_member_age
tab head_age_error

* ============================================================================
* 4. AGRICULTURAL LAND & CROP CHECKS
* ============================================================================

* Land area validation
gen land_error = 0
replace land_error = 1 if land_area < 0 | land_area > 500
tab land_error

* Land-Crop consistency
gen land_crop_error = 0
replace land_crop_error = 1 if land_area > 0 & crops_planted == 0
replace land_crop_error = 1 if land_area == 0 & crops_planted > 0
tab land_crop_error

* Crop diversity check
gen crop_error = 0
replace crop_error = 1 if crops_planted < 0 | crops_planted > 15
tab crop_error

* Crop production totals
gen crop_production_error = 0
replace crop_production_error = 1 if ///
    (crop1_area + crop2_area + crop3_area) > land_area
tab crop_production_error

* ============================================================================
* 5. LIVESTOCK CHECKS
* ============================================================================

* Livestock counts
gen livestock_error = 0
replace livestock_error = 1 if cattle < 0 | cattle > 1000
replace livestock_error = 1 if goats < 0 | goats > 1000
replace livestock_error = 1 if sheep < 0 | sheep > 1000
replace livestock_error = 1 if poultry < 0 | poultry > 5000
tab livestock_error

* Total livestock vs. land area (reasonableness check)
gen total_livestock = cattle + goats + sheep + (poultry/10)
gen livestock_land_ratio = total_livestock / land_area
replace livestock_land_ratio = 0 if land_area == 0

gen livestock_overload = 0
replace livestock_overload = 1 if livestock_land_ratio > 50 & land_area > 1
tab livestock_overload

* ============================================================================
* 6. INCOME & EXPENDITURE CHECKS
* ============================================================================

* Income range checks
gen income_error = 0
replace income_error = 1 if monthly_farm_income < 0 | monthly_farm_income > 1000000
replace income_error = 1 if monthly_off_farm_income < 0 | monthly_off_farm_income > 500000
tab income_error

* Income consistency
gen income_consistency_error = 0
replace income_consistency_error = 1 if ///
    (monthly_farm_income + monthly_off_farm_income) < 0
tab income_consistency_error

* ============================================================================
* 7. INTERVIEW DURATION & TIMING
* ============================================================================

* Interview duration
gen duration_error = 0
replace duration_error = 1 if interview_duration_minutes < 10
replace duration_error = 1 if interview_duration_minutes > 120
tab duration_error

* Interview timing (should be during reasonable hours)
gen interview_hour = hour(interview_time)
gen timing_error = 0
replace timing_error = 1 if interview_hour < 6 | interview_hour > 20
tab timing_error

* ============================================================================
* 8. GPS COORDINATE VALIDATION
* ============================================================================

* Latitude range
gen gps_lat_error = 0
replace gps_lat_error = 1 if gps_latitude < -90 | gps_latitude > 90
tab gps_lat_error

* Longitude range
gen gps_long_error = 0
replace gps_long_error = 1 if gps_longitude < -180 | gps_longitude > 180
tab gps_long_error

* GPS coordinates should be within province bounds
* (This requires province-specific boundaries - example for one province)
gen gps_bounds_error = 0
* Example: North province coordinates
replace gps_bounds_error = 1 if province == "North" & ///
    (gps_latitude < 15 | gps_latitude > 18)
replace gps_bounds_error = 1 if province == "North" & ///
    (gps_longitude < 100 | gps_longitude > 103)
tab gps_bounds_error

* ============================================================================
* 9. DUPLICATE CHECKS
* ============================================================================

* Exact duplicates
duplicates tag, gen(dup_flag)
tab dup_flag

* Same household visited twice
sort household_id interview_date
duplicates tag household_id, gen(hh_dup)
tab hh_dup

* Same enumerator, same day, same location (suspicious)
egen enum_day_location = group(enumerator_id interview_date ///
    gps_latitude gps_longitude)
tab enum_day_location

* ============================================================================
* 10. COMPOSITE DATA QUALITY SCORE
* ============================================================================

gen total_errors = age_error + hh_size_error + land_crop_error + ///
    livestock_error + income_error + duration_error + ///
    gps_lat_error + gps_long_error + dup_flag + timing_error

gen data_quality_score = 100 * (1 - (total_errors / 10))

tab total_errors
sum data_quality_score, detail

* ============================================================================
* 11. ENUMERATOR PERFORMANCE METRICS
* ============================================================================

* Quality by enumerator
bysort enumerator_id: gen enum_records = _N
bysort enumerator_id: gen enum_errors = sum(total_errors > 0)
gen enum_error_rate = 100 * enum_errors / enum_records

table enumerator_id, c(count enum_records mean data_quality_score ///
    mean enum_error_rate)

* ============================================================================
* 12. GENERATE EXCEPTION REPORT
* ============================================================================

* Flag records with any errors
gen needs_review = total_errors > 0 | missing_count > 2

* Create detailed exception log
preserve

keep if needs_review == 1
keep household_id enumerator_id province interview_date ///
    total_errors data_quality_score age_error hh_size_error ///
    land_crop_error livestock_error income_error duration_error ///
    gps_lat_error dup_flag

sort enumerator_id household_id
export delimited using "consistency_exceptions.csv", replace

restore

* ============================================================================
* 13. SUMMARY STATISTICS
* ============================================================================

di "=============================================="
di "CONSISTENCY CHECK SUMMARY"
di "=============================================="
di "Total records: " _N
di "Records needing review: " sum(needs_review)
di "Average data quality score: " round(mean(data_quality_score), 0.01)
di "Average errors per record: " round(mean(total_errors), 0.01)

di ""
di "Error Distribution:"
di "  Age errors: " sum(age_error)
di "  Household size errors: " sum(hh_size_error)
di "  Land-crop errors: " sum(land_crop_error)
di "  Livestock errors: " sum(livestock_error)
di "  Income errors: " sum(income_error)
di "  Duration errors: " sum(duration_error)
di "  GPS errors: " sum(gps_lat_error + gps_long_error)
di "  Duplicates: " sum(dup_flag)

di "=============================================="

* Save results
keep household_id enumerator_id province total_errors ///
    data_quality_score needs_review

order household_id enumerator_id province total_errors data_quality_score
sort province enumerator_id household_id

export delimited using "consistency_check_results.csv", replace

