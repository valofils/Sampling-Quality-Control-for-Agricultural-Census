# METHODOLOGY - Multi-Stage Stratified Sampling Design

## Overview

This document outlines the sampling methodology for the National Agricultural Census covering 12 provinces. The design uses a multi-stage stratified approach with optimal allocation to ensure representative coverage while maximizing efficiency.

## 1. Sampling Framework

### Population Universe
- **Geographic scope**: 12 provinces (North, Northeast, Central, East, Southeast, South, Southwest, West, Northwest, Northern Central, Southern Central, Capital Region)
- **Population unit**: Agricultural households
- **Target population**: Approximately 450,000 agricultural households
- **Survey population**: Households with agricultural activity

### Sampling Stages

#### Stage 1: Province Stratification
- Population stratified by province (12 strata)
- Each province treated as a distinct domain for analysis
- Provincial allocation: Proportional to population size (with adjustments for precision requirements)

#### Stage 2: District Sub-stratification
- Within each province, population stratified by district
- Approximately 25-30 districts per province
- Ensures geographic dispersion and coverage

#### Stage 3: Farm Size Stratification
- Stratification by farm size (hectares of land)
- **Stratum 1 (Small)**: < 0.5 hectares
- **Stratum 2 (Medium)**: 0.5 - 2.0 hectares
- **Stratum 3 (Large)**: 2.0 - 5.0 hectares
- **Stratum 4 (Very Large)**: > 5.0 hectares

Rationale: Farm size strongly correlates with production patterns, crop choices, and input use, making it a highly relevant stratification variable.

## 2. Sample Size Determination

### Overall Sample Size: 5,000 households

### Sample Size Calculation
```
n = (Z² × σ² × DEFF) / (e² × P × (1-P))

Where:
- Z = 1.96 (95% confidence level)
- σ² = Expected variance in key indicator
- DEFF = 1.5 (Design Effect for cluster sampling)
- e = 0.04 (4% margin of error)
- P = Expected prevalence of key indicator (~0.5)
```

### Minimum Sample Size per Stratum
- Minimum 5 households per stratum to enable variance estimation
- Minimum 30 households per district to support sub-domain analysis
- Minimum 150 households per province for meaningful provincial estimates

## 3. Allocation Method: Neyman Allocation

### Rationale
Neyman allocation allocates sample disproportionately to strata with:
1. Larger population sizes
2. Greater variability in key indicators

This minimizes sampling variance for a fixed sample size.

### Formula
```
n_h = (N_h × S_h / Σ(N_h × S_h)) × n

Where:
- n_h = Sample size for stratum h
- N_h = Population size in stratum h
- S_h = Standard deviation of key variable in stratum h
- n = Total sample size
```

### Implementation
For this census:
- **Small farms (Stratum 1)**: 30% allocation (highest variability)
- **Medium farms (Stratum 2)**: 35% allocation
- **Large farms (Stratum 3)**: 20% allocation
- **Very large farms (Stratum 4)**: 15% allocation

## 4. Sampling Procedure

### Random Selection
1. **Frame preparation**: Complete list of all households with identifying information
2. **Sorting**: Frame sorted by province, district, and stratum
3. **Systematic sampling**: Systematic selection within strata with random starting point
4. **Sampling interval**: k = N_h / n_h (recalculated for each stratum)

### Random Start
```
Random starting point: start = Random(1, k)
Selection rule: Select every kth household starting from 'start'
```

## 5. Sample Weights

### Design Weight
```
w_i = N_h / n_h

Where:
- N_h = Population count in stratum h
- n_h = Sample count in stratum h
```

### Interpretation
A weight of 5 means the household represents 5 similar households in the population.

### Weight Application
- Used in all statistical analyses to produce population estimates
- Weights integrated into Stata (`svy:` commands) and R (survey package)

## 6. Precision and Power

### Estimated Standard Errors
For key agriculture indicators (assuming 50% prevalence):

| Indicator | Province Level | District Level | National Level |
|-----------|----------------|-----------------|-----------------|
| Land ownership | ±4.2% | ±6.5% | ±1.8% |
| Crop cultivation | ±3.8% | ±5.9% | ±1.6% |
| Fertilizer use | ±4.1% | ±6.3% | ±1.7% |
| Livestock | ±3.9% | ±6.0% | ±1.6% |

### Design Effect
Estimated DEFF = 1.5 due to:
- Clustering within provinces/districts
- Stratification (reduces variance slightly)
- Unequal weighting

## 7. Coverage Targets

- **National coverage**: 90%+ of sampled households
- **Provincial coverage**: 85%+ per province
- **District coverage**: 70%+ per district
- **Revisit rate**: 10% of sampled households for QC verification

## 8. Sample Frame Construction

### Data Sources
1. National Population Census (most recent)
2. Agricultural extension agency records
3. Land registry databases
4. Local government administrative lists

### Frame Update
- Frame updated 2 weeks before fieldwork
- Addition of newly identified households
- Removal of non-agricultural or non-existent households
- GPS coordinates collected for all sampled households

### Frame Quality Indicators
- Completeness: 98%+
- Accuracy: Verified through spot checks in 5% of sampling units
- Duplicates: <0.5% of frame

## 9. Substitution Policy

### Acceptable Reasons for Substitution
- Household dissolved/moved away
- No one at home after 3 visits (only in specific situations)
- Household refusal (track in field log)
- GPS/location cannot be verified

### Unacceptable Substitutions
- Enumerator convenience
- Household too far
- Non-response without verification

### Tracking
- Substitutions recorded with reason codes
- Substitute located within same stratum
- Substitution documentation required

## 10. Estimation & Analysis

### Point Estimates
```
X̂ = Σ(w_i × x_i)

Where:
- w_i = Design weight for household i
- x_i = Value of variable for household i
```

### Variance Estimation (using Linearization)
Implemented through:
- Stata: `svy:` prefix commands
- R: `survey` package
- Excel: Provided variance calculation templates

## 11. Quality Assurance

### In-Sampling QA Measures
1. **Frame verification**: 5% sample spot-checked
2. **Selection validation**: Computer-generated sample audited
3. **Weight calculation**: Verified through cross-tabulation
4. **Stratum completeness**: All strata with n ≥ 5

### Post-Sampling QA
1. **Achieved distribution**: Compare to target allocation
2. **Non-response analysis**: Item and unit response rates
3. **Bias assessment**: Compare to census benchmarks
4. **Weight quality**: Check for extreme weights (outliers)

## References

- Neyman, J. (1934). "On the two different aspects of the representative method." Journal of the Royal Statistical Society.
- United Nations. (2008). Handbook on Master Sampling Frames for Agricultural Statistics.
- World Bank. (2012). Designing Agricultural Surveys for Developing Countries.

