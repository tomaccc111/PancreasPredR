test_that("predict_pancreas returns valid class labels on toy_pancreas", {
  data("toy_pancreas", package = "PancreasPredR")
  preds <- predict_pancreas(toy_pancreas)

  expect_type(preds, "character")
  expect_length(preds, nrow(toy_pancreas))
  expect_true(all(preds %in% c("Healthy", "Benign", "PDAC")))
})

test_that("predict_pancreas preserves the frozen model's expected labels", {
  data("toy_pancreas", package = "PancreasPredR")
  examples <- toy_pancreas[c(4, 7, 14), , drop = FALSE]

  expect_identical(predict_pancreas(examples), c("Healthy", "Benign", "PDAC"))
  expect_identical(predict_pancreas(examples[2, , drop = FALSE]), "Benign")
})

test_that("predict_pancreas safely ignores extra columns", {
  data("toy_pancreas", package = "PancreasPredR")
  df_extra <- toy_pancreas
  df_extra$sample_id <- paste0("P", seq_len(nrow(df_extra)))
  df_extra$extra_note <- "test"

  expect_equal(predict_pancreas(df_extra), predict_pancreas(toy_pancreas))
})

test_that("predict_pancreas validates inputs clearly", {
  data("toy_pancreas", package = "PancreasPredR")

  expect_error(predict_pancreas(as.matrix(toy_pancreas)), "must be a data.frame")
  expect_error(predict_pancreas(toy_pancreas[0, , drop = FALSE]), "at least one row")
  expect_error(predict_pancreas(toy_pancreas[, -1, drop = FALSE]), "Missing required feature")

  duplicate_age <- cbind(toy_pancreas, age = toy_pancreas$age)
  expect_error(predict_pancreas(duplicate_age), "Duplicate required feature column.*age")

  bad_sex <- toy_pancreas[1, , drop = FALSE]
  bad_sex$sex <- "Unknown"
  expect_error(predict_pancreas(bad_sex), "only 'M' or 'F'")
})

test_that("predict_pancreas rejects malformed measurements", {
  data("toy_pancreas", package = "PancreasPredR")
  example <- toy_pancreas[1, , drop = FALSE]

  expect_error(predict_pancreas(transform(example, LYVE1 = factor(LYVE1))), "LYVE1.*numeric vector")
  expect_error(predict_pancreas(transform(example, LYVE1 = "abc")), "LYVE1.*numeric vector")
  expect_error(predict_pancreas(transform(example, age = -1)), "age.*non-negative")
  expect_error(predict_pancreas(transform(example, LYVE1 = -1)), "LYVE1.*non-negative")
  expect_error(predict_pancreas(transform(example, LYVE1 = Inf)), "LYVE1.*finite")
  expect_error(predict_pancreas(transform(example, LYVE1 = NaN)), "LYVE1.*finite")
})

test_that("predict_pancreas identifies the row and columns with missing values", {
  data("toy_pancreas", package = "PancreasPredR")
  examples <- toy_pancreas[1:2, , drop = FALSE]

  examples$creatinine[2] <- NA_real_
  examples$TFF1[2] <- NA_real_
  expect_error(predict_pancreas(examples), "Row 2 is missing required inputs.*creatinine, TFF1")
  expect_error(predict_pancreas(transform(examples, sex = NA)), "Row 1.*sex")
  expect_error(predict_pancreas(transform(examples, age = NA)), "Row 1.*age")
})

test_that("predict_pancreas rejects extreme values before predicting", {
  data("toy_pancreas", package = "PancreasPredR")
  examples <- toy_pancreas[1:2, , drop = FALSE]

  examples$age[2] <- 1e40
  expect_error(predict_pancreas(examples), "Row 2 produces an out-of-range model feature.*age")

  tiny_creatinine <- transform(examples[1, , drop = FALSE], creatinine = 0, LYVE1 = 1e308)
  expect_error(predict_pancreas(tiny_creatinine), "Row 1 produces an out-of-range model feature.*LYVE1")
})
