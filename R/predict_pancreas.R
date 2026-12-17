# ==============================================================================
# R/predict_pancreas.R
# Exported two-stage cascade prediction function and internal helpers
# ==============================================================================

#' Predict Pancreatic Condition Using Two-Stage Urinary Biomarker Models
#'
#' Applies the pre-trained BIO215 two-stage XGBoost cascade model to a
#' \code{data.frame} of non-invasive urinary biomarkers and clinical
#' demographics, returning classified diagnostic labels (not class
#' probabilities).
#'
#' @details
#' The prediction pipeline uses two sequential stages fitted on the training
#' partition of the Debernardi et al. (2020) cohort:
#' \enumerate{
#'   \item \strong{Stage 1 (Screening)}: Classifies each subject as
#'     \code{"Healthy"} versus \code{"Abnormal"}.
#'   \item \strong{Stage 2 (Differentiation)}: Subjects flagged as abnormal in
#'     Stage 1 are passed to Stage 2 to differentiate \code{"Benign"}
#'     hepatobiliary disease from \code{"PDAC"} (pancreatic ductal
#'     adenocarcinoma).
#' }
#'
#' Each row must provide all six inputs. A missing input produces an error
#' because performance was evaluated using complete measurements.
#' Transformed and scaled features used by the model must fit within the
#' numeric range of XGBoost.
#'
#' @param newdata A non-empty \code{data.frame} containing each of the six
#'   required input columns once: \code{age} (numeric, years),
#'   \code{sex} (character or factor, \code{"M"} or \code{"F"}, ignoring case
#'   and surrounding spaces), \code{creatinine} (numeric, mg/ml),
#'   \code{LYVE1} (numeric, ng/ml), \code{REG1B} (numeric, ng/ml), and
#'   \code{TFF1} (numeric, ng/ml). Observed measurements must be finite and
#'   non-negative. Numeric columns supplied as text or factors are rejected.
#'   Extra columns, such as patient IDs, are ignored.
#'
#' @return A character vector of predicted diagnostic class labels
#'   (\code{"Healthy"}, \code{"Benign"}, or \code{"PDAC"}) with length equal to
#'   \code{nrow(newdata)}.
#'
#' @examples
#' data("toy_pancreas", package = "PancreasPredR")
#' preds <- predict_pancreas(toy_pancreas)
#' print(preds)
#'
#' # Single-patient prediction (e.g., manual Shiny UI input)
#' predict_pancreas(toy_pancreas[1, , drop = FALSE])
#'
#' @importFrom stats predict
#' @importFrom xgboost xgb.load.raw
#' @export
predict_pancreas <- function(newdata) {
  eng <- .engineer_pancreas_features(newdata)

  # Stage 1: Healthy (0) vs Abnormal (1)
  X1 <- .apply_pancreas_scaler(eng, .pancreas_bundle$stage1$scaler, seq_len(nrow(eng)))
  b1 <- xgboost::xgb.load.raw(.pancreas_bundle$stage1$raw_booster)
  p_abnormal <- as.numeric(stats::predict(b1, newdata = as.matrix(X1)))
  is_abnormal <- p_abnormal >= .pancreas_bundle$stage1$threshold

  # Stage 2: Benign (0) vs PDAC (1) for subjects flagged as abnormal
  final_class <- rep("Healthy", nrow(eng))
  if (any(is_abnormal)) {
    abnormal_rows <- which(is_abnormal)
    X2 <- .apply_pancreas_scaler(
      eng[abnormal_rows, , drop = FALSE], .pancreas_bundle$stage2$scaler, abnormal_rows
    )
    b2 <- xgboost::xgb.load.raw(.pancreas_bundle$stage2$raw_booster)
    p_pdac <- as.numeric(stats::predict(b2, newdata = as.matrix(X2)))
    final_class[is_abnormal] <- ifelse(
      p_pdac >= .pancreas_bundle$stage2$threshold,
      "PDAC",
      "Benign"
    )
  }

  as.character(final_class)
}

# Internal: validate input data.frame and compute deterministic engineered features
.engineer_pancreas_features <- function(df) {
  if (!is.data.frame(df)) {
    stop("`newdata` must be a data.frame.", call. = FALSE)
  }
  if (nrow(df) == 0L) {
    stop("`newdata` must contain at least one row.", call. = FALSE)
  }

  req_cols <- c("age", "sex", "creatinine", "LYVE1", "REG1B", "TFF1")
  missing_cols <- setdiff(req_cols, colnames(df))
  if (length(missing_cols) > 0L) {
    stop(
      "Missing required feature column(s): ",
      paste(missing_cols, collapse = ", "),
      call. = FALSE
    )
  }

  duplicate_cols <- intersect(req_cols, names(df)[duplicated(names(df))])
  if (length(duplicate_cols) > 0L) {
    stop(
      "Duplicate required feature column(s): ",
      paste(duplicate_cols, collapse = ", "),
      call. = FALSE
    )
  }

  sex <- df[["sex"]]
  if (!is.null(dim(sex)) ||
      !(is.character(sex) || is.factor(sex) || (is.logical(sex) && all(is.na(sex))))) {
    stop("`sex` must be a character or factor vector.", call. = FALSE)
  }
  sex_chr <- toupper(trimws(as.character(sex)))
  invalid_sex <- !is.na(sex_chr) & !(sex_chr %in% c("M", "F"))
  if (any(invalid_sex)) {
    stop("`sex` must contain only 'M' or 'F' values.", call. = FALSE)
  }

  out <- data.frame(
    age        = .validate_pancreas_numeric(df[["age"]], "age"),
    sex_male   = ifelse(sex_chr == "M", 1, 0),
    creatinine = .validate_pancreas_numeric(df[["creatinine"]], "creatinine"),
    LYVE1      = .validate_pancreas_numeric(df[["LYVE1"]], "LYVE1"),
    REG1B      = .validate_pancreas_numeric(df[["REG1B"]], "REG1B"),
    TFF1       = .validate_pancreas_numeric(df[["TFF1"]], "TFF1"),
    stringsAsFactors = FALSE
  )

  missing_inputs <- is.na(out)
  incomplete_rows <- which(rowSums(missing_inputs) > 0L)
  if (length(incomplete_rows) > 0L) {
    row <- incomplete_rows[[1L]]
    stop(
      sprintf("Row %d is missing required inputs (%s).",
              row, paste(req_cols[missing_inputs[row, ]], collapse = ", ")),
      call. = FALSE
    )
  }

  eps <- 1e-4
  out$log_creatinine    <- log1p(pmax(out$creatinine, 0))
  out$log_LYVE1         <- log1p(pmax(out$LYVE1, 0))
  out$log_REG1B         <- log1p(pmax(out$REG1B, 0))
  out$log_TFF1          <- log1p(pmax(out$TFF1, 0))
  out$log_LYVE1_per_Cr  <- log1p(pmax(out$LYVE1, 0) / (pmax(out$creatinine, 0) + eps))
  out$log_REG1B_per_Cr  <- log1p(pmax(out$REG1B, 0) / (pmax(out$creatinine, 0) + eps))
  out$log_TFF1_per_Cr   <- log1p(pmax(out$TFF1, 0)  / (pmax(out$creatinine, 0) + eps))
  out$biomarker_sum_log <- out$log_LYVE1 + out$log_REG1B + out$log_TFF1
  out$LYVE1_x_TFF1_log  <- out$log_LYVE1 * out$log_TFF1
  out$REG1B_minus_TFF1  <- out$log_REG1B - out$log_TFF1
  out$age_x_logLYVE1    <- out$age * out$log_LYVE1

  out
}

.validate_pancreas_numeric <- function(values, name) {
  if (is.null(dim(values)) && is.logical(values) && all(is.na(values))) {
    return(as.numeric(values))
  }
  if (!is.numeric(values) || is.complex(values) || !is.null(dim(values))) {
    stop(sprintf("`%s` must be a numeric vector.", name), call. = FALSE)
  }
  if (any(is.infinite(values) | is.nan(values) | values < 0, na.rm = TRUE)) {
    stop(sprintf("`%s` must contain finite, non-negative values.", name), call. = FALSE)
  }
  as.numeric(values)
}

# Internal: apply frozen z-score scaling and check the matrix before prediction
.apply_pancreas_scaler <- function(X_new, scaler, input_rows) {
  X <- X_new[, scaler$feature_names, drop = FALSE]
  # XGBoost stores feature values as IEEE 754 single-precision floats.
  max_float32 <- (2 - 2^-23) * 2^127
  for (nm in scaler$feature_names) {
    scaled <- (X[[nm]] - scaler$means[[nm]]) / scaler$sds[[nm]]
    invalid <- which(!is.finite(scaled) | abs(scaled) > max_float32)
    if (length(invalid) > 0L) {
      stop(
        sprintf(
          "Row %d produces an out-of-range model feature (%s). Check the input values and units.",
          input_rows[invalid[[1L]]], nm
        ),
        call. = FALSE
      )
    }
    X[[nm]] <- scaled
  }
  X
}
