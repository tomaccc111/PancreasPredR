# ==============================================================================
# data-raw/build_package_data.R
# Builds internal model data (R/sysdata.rda), public example data
# (data/toy_pancreas.rda), and copies figures for README.Rmd.
# ==============================================================================

library(xgboost)

handoff_dir <- "../BIO215_Pancreatic_ML/outputs/handoff"
fig_dir     <- "../BIO215_Pancreatic_ML/outputs/figures"

bundle_raw <- readRDS(file.path(handoff_dir, "model_bundle.rds"))
if (!identical(c(bundle_raw$stage1$model_type, bundle_raw$stage2$model_type), rep("XGBoost", 2L))) {
  stop("The package data builder requires two XGBoost models.")
}

# Serialize boosters to portable UBJ bytes for installed package inference.
serialize_booster <- function(fit) {
  xgboost::xgb.save.raw(fit, raw_format = "ubj")
}

.pancreas_bundle <- list(
  project      = bundle_raw$project,
  dataset      = bundle_raw$dataset,
  raw_features = bundle_raw$raw_features,
  class_levels = bundle_raw$class_levels,
  stage1 = list(
    model_type  = bundle_raw$stage1$model_type,
    feature_set = bundle_raw$stage1$feature_set,
    scaler      = bundle_raw$stage1$scaler,
    threshold   = bundle_raw$stage1$threshold,
    raw_booster = serialize_booster(bundle_raw$stage1$model$fit)
  ),
  stage2 = list(
    model_type  = bundle_raw$stage2$model_type,
    feature_set = bundle_raw$stage2$feature_set,
    scaler      = bundle_raw$stage2$scaler,
    threshold   = bundle_raw$stage2$threshold,
    raw_booster = serialize_booster(bundle_raw$stage2$model$fit)
  )
)

# Check the package implementation before replacing its frozen model data.
training_code <- new.env(parent = baseenv())
package_code <- new.env(parent = baseenv())
sys.source("../BIO215_Pancreatic_ML/R/00_helpers.R", envir = training_code)
sys.source("R/predict_pancreas.R", envir = package_code)
package_code$.pancreas_bundle <- .pancreas_bundle
test_data <- readRDS("../BIO215_Pancreatic_ML/data/processed/splits.rds")$test_df
test_data <- test_data[, bundle_raw$raw_features, drop = FALSE]
expected <- training_code$predict_pancreas_cascade(test_data, bundle_raw)
actual <- package_code$predict_pancreas(test_data)
if (!identical(expected, actual)) stop("Package and training predictions differ on the held-out split.")
cat(sprintf("[data-raw] Verified package predictions for all %d test rows.\n", nrow(test_data)))

dir.create("R", showWarnings = FALSE)
dir.create("data", showWarnings = FALSE)
dir.create("man/figures", recursive = TRUE, showWarnings = FALSE)

# Save internal package data (invisible to user workspace, auto-loaded by package)
save(.pancreas_bundle, file = "R/sysdata.rda", compress = "xz")

# Save public toy_pancreas dataset
toy_pancreas <- utils::read.csv(
  file.path(handoff_dir, "toy_pancreas.csv"),
  stringsAsFactors = FALSE
)
save(toy_pancreas, file = "data/toy_pancreas.rda", compress = "xz")

# Copy performance and SHAP figures for README.Rmd
file.copy(
  file.path(fig_dir, "Fig1_Performance_Panels.png"),
  "man/figures/Fig1_Performance_Panels.png",
  overwrite = TRUE
)
file.copy(
  file.path(fig_dir, "Fig2_Interpretation_SHAP_Panels.png"),
  "man/figures/Fig2_Interpretation_SHAP_Panels.png",
  overwrite = TRUE
)

cat("[data-raw] Successfully built R/sysdata.rda, data/toy_pancreas.rda, and man/figures/!\n")
