/*==============================================================================
MULTI-STAGE STRATIFIED SAMPLING DESIGN - NATIONAL AGRICULTURAL CENSUS
==============================================================================
Purpose:  Generate stratified random sample with optimal allocation
Author:   Data Quality Team
Date:     2024
Census:   National Agricultural Census (12 Provinces)
==============================================================================*/

clear all
set seed 12345
set max_memory 2g

* ============================================================================
* STEP 1: LOAD POPULATION FRAME
* ============================================================================

insheet using "population_frame.csv", clear
describe

* Ensure key variables exist
confirm variable province district stratum household_id
confirm numeric variable hh_size land_area crops

* ============================================================================
* STEP 2: STRATIFICATION VARIABLES
* ============================================================================

* Province stratification (already in data)
tab province, missing

* District stratification within provinces
gen prov_dist = province + "_" + string(district, "%02.0f")
tab prov_dist

* Stratum definition (based on land area and crops)
gen stratum_cat = .
replace stratum_cat = 1 if land_area < 0.5 & crops <= 2
replace stratum_cat = 2 if land_area >= 0.5 & land_area < 2 & crops <= 3
replace stratum_cat = 3 if land_area >= 2 & land_area < 5 & crops >= 2
replace stratum_cat = 4 if land_area >= 5

label define stratum 1 "Small (<0.5ha)" 2 "Medium (0.5-2ha)" ///
                      3 "Large (2-5ha)" 4 "Very Large (5ha+)"
label values stratum_cat stratum

tab stratum_cat, missing

* ============================================================================
* STEP 3: POPULATION SIZE BY STRATUM
* ============================================================================

* Count population in each stratum
bysort province stratum_cat: gen N_stratum = _N
gen prov_stratum = province + "_" + string(stratum_cat)

* Overall population size
gen N_total = _N
count
di "Total households in frame: " r(N)

* Tabulate population distribution
tabulate province stratum_cat, row

* ============================================================================
* STEP 4: SAMPLE SIZE ALLOCATION (NEYMAN ALLOCATION)
* ============================================================================

* Target total sample size
local total_sample = 5000

* Calculate standard deviation within each stratum (proxy: land_area variation)
bysort province stratum_cat: gen sd_stratum = sd(land_area)
replace sd_stratum = 1 if missing(sd_stratum)

* Neyman allocation: n_h = (N_h * S_h) / sum(N_h * S_h) * n
bysort province stratum_cat: gen nh_numerator = N_stratum * sd_stratum
bysort province: gen nh_denom = sum(N_stratum * sd_stratum)

gen sample_size_stratum = round((nh_numerator / nh_denom[_N]) * `total_sample')

* Ensure minimum allocation per stratum (at least 5 per stratum)
replace sample_size_stratum = 5 if sample_size_stratum < 5

* Adjust for rounding
bysort province stratum_cat: gen adjustment = 1 if _n == 1
bysort province: gen total_assigned = sum(sample_size_stratum * adjustment)
bysort province: replace sample_size_stratum = sample_size_stratum + ///
    (`total_sample'/12 - total_assigned[_N]) if _n == _N & adjustment == 1

* Display allocation
table province stratum_cat, c(count N_stratum mean sample_size_stratum)

di "Total allocated: " `total_sample'

* ============================================================================
* STEP 5: SYSTEMATIC SAMPLING WITHIN STRATA
* ============================================================================

* Sort by province and stratum for systematic selection
sort province stratum_cat household_id
gen row_num = _n

* Random starting point within each stratum
bysort province stratum_cat: gen k = ceil(N_stratum / sample_size_stratum[1])
bysort province stratum_cat: gen start = ceil(runiform() * k)
bysort province stratum_cat: gen sampling_interval = k

* Select sample (systematic with random start)
bysort province stratum_cat: gen selected = 0
bysort province stratum_cat: replace selected = 1 if ///
    mod(_n - start[1], sampling_interval[1]) == 0 & _n >= start[1]

* Adjust if not enough selected (rare cases)
bysort province stratum_cat: gen n_selected = sum(selected)
bysort province stratum_cat: replace selected = 1 if ///
    n_selected[_N] < sample_size_stratum[1] & selected == 0 & ///
    _n <= sample_size_stratum[1]

* Count selections
count if selected == 1
di "Final sample size: " r(N)

* ============================================================================
* STEP 6: CREATE SAMPLING WEIGHTS
* ============================================================================

* Sampling weight = Population / Sample
gen sampling_weight = N_stratum / sample_size_stratum if selected == 1
replace sampling_weight = . if selected != 1

summary sampling_weight if selected == 1

* ============================================================================
* STEP 7: OUTPUT SELECTED SAMPLE
* ============================================================================

keep if selected == 1
keep household_id province district prov_dist stratum_cat sampling_weight ///
     land_area crops hh_size

order household_id province district stratum_cat sampling_weight

sort province stratum_cat household_id

* Save sample frame
export delimited using "sample_frame_selected.csv", replace

* Create summary statistics
preserve
keep if stratum_cat != .
contract province stratum_cat, freq(n_selected)
gen pct_of_total = 100 * n_selected / 5000
export delimited using "sample_allocation_summary.csv", replace
restore

* ============================================================================
* STEP 8: VALIDATION & DIAGNOSTICS
* ============================================================================

di "=============================================="
di "SAMPLING DESIGN VALIDATION"
di "=============================================="

* Check sample distribution
tab province, missing
tab stratum_cat, missing

* Weight statistics
di "Sampling Weight Summary"
sum sampling_weight

* Design effect calculation
gen weight_squared = sampling_weight^2
gen deff = sum(weight_squared) / _N / (1/_N)^2
di "Design Effect: " deff[_N]

* Ensure minimal stratum coverage
bysort province stratum_cat: gen stratum_n = _N
tab province if stratum_n < 5

di "=============================================="
di "SAMPLING COMPLETE"
di "Sample size: " _N
di "Output: sample_frame_selected.csv"
di "=============================================="

