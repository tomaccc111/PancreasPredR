#' Example Urinary Biomarker Dataset for Testing PancreasPredR
#'
#' A balanced toy dataset containing 15 de-identified subjects (5 Healthy
#' controls, 5 Benign hepatobiliary disease cases, and 5 Pancreatic Ductal
#' Adenocarcinoma [PDAC] cases) sampled from the held-out test split of the
#' Debernardi et al. (2020) cohort. Provided for testing
#' \code{\link{predict_pancreas}}.
#'
#' @format A \code{data.frame} with 15 rows and 6 feature columns:
#' \describe{
#'   \item{age}{Numeric. Patient age at diagnosis (years).}
#'   \item{sex}{Character. Biological sex (\code{"M"} or \code{"F"}).}
#'   \item{creatinine}{Numeric. Urinary creatinine concentration (mg/ml).}
#'   \item{LYVE1}{Numeric. Urinary LYVE1 concentration (ng/ml).}
#'   \item{REG1B}{Numeric. Urinary REG1B concentration (ng/ml).}
#'   \item{TFF1}{Numeric. Urinary TFF1 concentration (ng/ml).}
#' }
#'
#' @source Debernardi, S. et al. (2020). A combination of urinary biomarker
#'   panel and PancRISK score for earlier detection of pancreatic cancer:
#'   A case-control study. \emph{PLOS Medicine}, 17(12), e1003489.
#'   Kaggle: \url{https://www.kaggle.com/datasets/johnjdavisiv/urinary-biomarkers-for-pancreatic-cancer}
"toy_pancreas"
