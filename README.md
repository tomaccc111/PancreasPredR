
<!-- README.md is generated from README.Rmd. Please edit that file -->



# PancreasPredR

**PancreasPredR** implements a reproducible two-stage cascade machine learning
model for non-invasive pancreatic cancer screening and differentiation using
urinary biomarkers (`creatinine`, `LYVE1`, `REG1B`, `TFF1`) and clinical
demographics (`age`, `sex`), trained on the
[Debernardi et al. (2020) Kaggle dataset](https://www.kaggle.com/datasets/johnjdavisiv/urinary-biomarkers-for-pancreatic-cancer).

- **Stage 1 (Screening)**: Differentiates **Healthy** controls from **Abnormal**
  pancreatic conditions using an XGBoost classifier with 17 domain-engineered
  features (including creatinine-normalized urinary ratios and interaction
  terms).
- **Stage 2 (Differentiation)**: Classifies Stage 1 abnormal cases into
  **Benign** hepatobiliary disease versus **PDAC** (pancreatic ductal
  adenocarcinoma) using an XGBoost classifier on the 6 core features.

## Installation

The frozen model was verified with R 4.6.1 and `xgboost` 3.2.1.1.

To install from a local copy, run this command in the repository root.

```sh
R CMD INSTALL .
```

You can install the development version of **PancreasPredR** directly from
GitHub using `remotes`.

```r
# install.packages("remotes")
remotes::install_github("tomaccc111/PancreasPredR")
```

## Usage Example

`predict_pancreas()` accepts a `data.frame` containing the 6 required input
columns (`age`, `sex`, `creatinine`, `LYVE1`, `REG1B`, `TFF1`) and returns a
character vector of predicted diagnostic labels (`"Healthy"`, `"Benign"`, or
`"PDAC"`):

Every row must provide all six inputs. The model was evaluated using complete
measurements, so the function reports the first row with missing inputs and
names the fields that need values. Use finite, nonnegative numeric measurements
and `M` or `F` for `sex`. Values that produce an out-of-range model feature after
transformation or scaling also produce an error. See `?predict_pancreas` for the
input units and accepted column types.


``` r
library(PancreasPredR)

# Load the built-in 15-patient balanced toy dataset
data("toy_pancreas", package = "PancreasPredR")
head(toy_pancreas)
#>   age sex creatinine      LYVE1      REG1B       TFF1
#> 1  55   M    0.57681 2.79505400  12.350650  58.077950
#> 2  28   F    0.32799 0.00131196   7.520023  19.210785
#> 3  58   F    1.73043 5.11356000 143.875900 515.300000
#> 4  60   F    0.50895 0.00203580  24.366000  19.698000
#> 5  58   F    1.19886 3.04346500  37.135014 167.871849
#> 6  30   F    1.43637 5.53940800  50.443673   4.471384

# Batch prediction (returns classified outcomes, not probabilities)
preds <- predict_pancreas(toy_pancreas)
table(Predicted = preds)
#> Predicted
#>  Benign Healthy    PDAC 
#>       4       4       7

# Single-patient prediction
predict_pancreas(toy_pancreas[1, , drop = FALSE])
#> [1] "Benign"
```

## Model Performance Summary

Both classifiers share a fixed stratified 80/20 split
(`Train_All = 471`, `Test_All = 119`). Stage 2's component metrics use the
82 held-out samples whose **recorded diagnoses** were Benign or PDAC. The
end-to-end metrics reflect predictions on all 119 samples, including errors
in Stage 1 routing.

| Evaluation Stage | Selected Model & Features | Held-Out AUROC | Held-Out AUPRC | Accuracy | Sensitivity / Recall | Specificity | F1 |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Stage 1 (Healthy vs Abnormal)** (`n = 119`) | XGBoost + Engineered_17 | 0.865 | 0.936 | 77.3% | 87.8% | 54.1% | 0.842 |
| **Stage 2 (known Benign or PDAC)** (`n = 82`) | XGBoost + Raw_6 | 0.883 | 0.871 | 81.7% | 90.0% | 73.8% | 0.828 |
| **End-to-End 3-Class Cascade** (`n = 119`) | Stage 1 -> Stage 2 | — | — | 64.7% | PDAC Recall: 90.0% (36/40; 0 missed as Healthy) | — | Macro-F1: 0.637 |

The cascade classified four PDAC samples as Benign and classified 17 samples
without PDAC as PDAC. These metrics come from an internal split of a
case-control cohort. All healthy controls came from one collection site.
Performance in an independent screening population remains unknown.

### Performance Curves & Confusion Matrix

![Figure 1: Held-out ROC/PRC curves, 5-fold CV model and feature-set comparison, and end-to-end 3-class cascade confusion matrix.](man/figures/Fig1_Performance_Panels.png)

### Feature Importance & SHAP Interpretability

![Figure 2: Probability-scale SHAP importance and direction for the six original inputs, with derived features recomputed together. Stage 2 explains the known abnormal subset.](man/figures/Fig2_Interpretation_SHAP_Panels.png)

## Interactive Shiny Application

The companion Shiny application uses the same trained models and decision
thresholds. The course report includes the link to the application.
