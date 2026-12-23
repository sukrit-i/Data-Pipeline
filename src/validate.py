import logging

import pandas as pd


logger = logging.getLogger(__name__)

# Final merged sales dataset produced by transform.py
EXPECTED_SALES_COLUMN_COUNT = 29
SALES_PRIMARY_KEYS = ["order_id", "customer_id"]

# Payment summary produced by transform_payments()
EXPECTED_PAYMENT_COLUMN_COUNT = 3
PAYMENT_PRIMARY_KEYS = ["order_id"]


class ValidationError(Exception):
    """Raised when transformed data fails a pre-load check."""


def _null_primary_key_counts(df, primary_keys):
    missing_columns = [key for key in primary_keys if key not in df.columns]
    if missing_columns:
        raise ValidationError(
            "Primary key columns missing from DataFrame: "
            + ", ".join(missing_columns)
        )

    counts = {}
    for key in primary_keys:
        null_mask = df[key].isna()
        if pd.api.types.is_string_dtype(df[key]) or df[key].dtype == object:
            null_mask = null_mask | (df[key].astype(str).str.strip() == "")
        counts[key] = int(null_mask.sum())
    return counts


def validate_dataframe(
    df,
    dataset_name,
    expected_column_count,
    primary_keys,
):
    """
    Check a transformed DataFrame before loading.

    Verifies expected column count, logs total row count, checks for
    null primary keys, and flags duplicate rows.
    """
    if not isinstance(df, pd.DataFrame):
        raise ValidationError(
            f"{dataset_name}: expected a pandas DataFrame, got {type(df).__name__}"
        )

    errors = []

    column_count = df.shape[1]
    if column_count != expected_column_count:
        errors.append(
            f"{dataset_name}: expected {expected_column_count} columns, "
            f"found {column_count}"
        )
    else:
        logger.info(
            "%s: column count OK (%s)",
            dataset_name,
            column_count,
        )

    row_count = len(df)
    logger.info("%s: total row count = %s", dataset_name, f"{row_count:,}")

    null_counts = _null_primary_key_counts(df, primary_keys)
    for key, null_count in null_counts.items():
        if null_count:
            errors.append(
                f"{dataset_name}: {null_count:,} null values in primary key '{key}'"
            )
        else:
            logger.info(
                "%s: primary key '%s' has no null values",
                dataset_name,
                key,
            )

    duplicate_count = int(df.duplicated().sum())
    if duplicate_count:
        logger.warning(
            "%s: flagged %s duplicate rows",
            dataset_name,
            f"{duplicate_count:,}",
        )
        errors.append(
            f"{dataset_name}: flagged {duplicate_count:,} duplicate rows"
        )
    else:
        logger.info("%s: no duplicate rows found", dataset_name)

    if errors:
        for error in errors:
            logger.error(error)
        raise ValidationError("; ".join(errors))

    logger.info("%s: validation passed", dataset_name)
    return True


def validate_transformed_data(sales_df, payments_df):
    """Validate both transformed outputs before SQL Server load."""
    validate_dataframe(
        sales_df,
        dataset_name="ecommerce_sales",
        expected_column_count=EXPECTED_SALES_COLUMN_COUNT,
        primary_keys=SALES_PRIMARY_KEYS,
    )
    validate_dataframe(
        payments_df,
        dataset_name="payment_summary",
        expected_column_count=EXPECTED_PAYMENT_COLUMN_COUNT,
        primary_keys=PAYMENT_PRIMARY_KEYS,
    )
    logger.info("All transformed datasets passed validation.")
    return True


if __name__ == "__main__":
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s | %(levelname)s | %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S",
    )

    sales = pd.read_csv("data/processed/ecommerce_sales.csv")
    payments = pd.read_csv("data/processed/payment_summary.csv")
    validate_transformed_data(sales, payments)
