import pandas as pd
import pyodbc
import os
from pathlib import Path

from dotenv import load_dotenv


# ==========================================================
# CONFIGURATION
# ==========================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent
load_dotenv(PROJECT_ROOT / ".env")


def _env(name, default=""):
    value = os.getenv(name, default)
    if value is None:
        return default
    return value.strip()


def _odbc_brace(value):
    text = str(value)
    if text.startswith("{") and text.endswith("}"):
        return text
    return "{" + text.replace("}", "}}") + "}"


def build_connection_string():
    server = _env("DB_SERVER", "localhost")
    database = _env("DB_NAME", "EcommerceDW")
    driver = _env("DB_DRIVER", "ODBC Driver 18 for SQL Server")
    user = _env("DB_USER")
    password = _env("DB_PASSWORD")

    parts = [
        f"DRIVER={_odbc_brace(driver)}",
        f"SERVER={server}",
        f"DATABASE={database}",
        "TrustServerCertificate=yes",
    ]

    # Fall back to local Windows Authentication when credentials are empty.
    if user and password:
        parts.append(f"UID={_odbc_brace(user)}")
        parts.append(f"PWD={_odbc_brace(password)}")
    else:
        parts.append("Trusted_Connection=yes")

    return ";".join(parts) + ";"


SERVER = _env("DB_SERVER", "localhost")
DATABASE = _env("DB_NAME", "EcommerceDW")
CONNECTION_STRING = build_connection_string()


# ==========================================================
# DATABASE CONNECTION
# ==========================================================

def create_connection():

    conn = pyodbc.connect(build_connection_string())

    print("SQL Server connection successful.")

    return conn


# ==========================================================
# LOAD ECOMMERCE SALES
# ==========================================================

def load_ecommerce_sales(conn):

    file_path = "data/processed/ecommerce_sales.csv"

    print("\nReading ecommerce_sales.csv...")

    df = pd.read_csv(file_path)

    print("Rows:", len(df))

    # --------------------------------------------------
    # DATETIME COLUMNS
    # --------------------------------------------------

    datetime_columns = [
        "order_purchase_timestamp",
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "order_estimated_delivery_date",
        "shipping_limit_date"
    ]

    for column in datetime_columns:
        df[column] = pd.to_datetime(
            df[column],
            errors="coerce"
        )

    # --------------------------------------------------
    # INTEGER COLUMNS
    # --------------------------------------------------

    integer_columns = [
        "customer_zip_code_prefix",
        "order_item_id",
        "product_name_lenght",
        "product_description_lenght",
        "product_photos_qty"
    ]

    for column in integer_columns:

        df[column] = pd.to_numeric(
            df[column],
            errors="coerce"
        )

        df[column] = df[column].round()

    # --------------------------------------------------
    # DECIMAL COLUMNS
    # --------------------------------------------------

    decimal_columns = [
        "delivery_days",
        "price",
        "freight_value",
        "total_item_value",
        "product_weight_g",
        "product_length_cm",
        "product_height_cm",
        "product_width_cm"
    ]

    for column in decimal_columns:

        df[column] = pd.to_numeric(
            df[column],
            errors="coerce"
        )

        df[column] = df[column].round(2)

    # --------------------------------------------------
    # CHECK NUMERIC RANGES
    # --------------------------------------------------

    print("\nChecking numeric ranges...")

    print(
        "Maximum total_item_value:",
        df["total_item_value"].max()
    )

    print(
        "Maximum price:",
        df["price"].max()
    )

    print(
        "Maximum freight_value:",
        df["freight_value"].max()
    )

    print(
        "Maximum product_weight_g:",
        df["product_weight_g"].max()
    )

    # --------------------------------------------------
    # CONVERT NaN / NaT TO NONE
    # --------------------------------------------------

    df = df.astype(object)

    df = df.where(
        pd.notnull(df),
        None
    )

    cursor = conn.cursor()

    # --------------------------------------------------
    # INSERT QUERY
    # --------------------------------------------------

    insert_query = """
    INSERT INTO staging.ecommerce_sales (
        order_id,
        customer_id,
        order_status,
        order_purchase_timestamp,
        order_approved_at,
        order_delivered_carrier_date,
        order_delivered_customer_date,
        order_estimated_delivery_date,
        delivery_days,
        is_late,
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state,
        order_item_id,
        product_id,
        seller_id,
        shipping_limit_date,
        price,
        freight_value,
        total_item_value,
        product_category_name,
        product_name_lenght,
        product_description_lenght,
        product_photos_qty,
        product_weight_g,
        product_length_cm,
        product_height_cm,
        product_width_cm
    )
    VALUES (
        ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
        ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
        ?, ?, ?, ?, ?, ?, ?, ?, ?
    )
    """

    data = list(
        df.itertuples(
            index=False,
            name=None
        )
    )

    print("\nUploading ecommerce sales data...")

    # --------------------------------------------------
    # LOAD IN CHUNKS
    # --------------------------------------------------

    chunk_size = 5000

    total_loaded = 0

    for start in range(
        0,
        len(data),
        chunk_size
    ):

        chunk = data[
            start:start + chunk_size
        ]

        try:

            cursor.executemany(
                insert_query,
                chunk
            )

            conn.commit()

            total_loaded += len(chunk)

            print(
                f"Loaded {total_loaded:,} / "
                f"{len(data):,} rows"
            )

        except Exception as e:

            conn.rollback()

            print(
                f"\nERROR while loading rows "
                f"{start} to "
                f"{start + len(chunk) - 1}"
            )

            print(e)

            raise

    cursor.close()

    print(
        f"\nSuccessfully loaded "
        f"{total_loaded:,} rows into "
        f"staging.ecommerce_sales"
    )

# ==========================================================
# LOAD PAYMENT SUMMARY
# ==========================================================

def load_payment_summary(conn):

    file_path = "data/processed/payment_summary.csv"

    print("\nReading payment_summary.csv...")

    df = pd.read_csv(file_path)

    print("Rows:", len(df))

    df = df.where(pd.notnull(df), None)

    cursor = conn.cursor()

    cursor.fast_executemany = True

    insert_query = """
    INSERT INTO staging.payment_summary (
        order_id,
        total_payment_value,
        payment_installments
    )
    VALUES (?, ?, ?)
    """

    data = list(
        df.itertuples(
            index=False,
            name=None
        )
    )

    print("Uploading payment summary...")

    cursor.executemany(
        insert_query,
        data
    )

    conn.commit()

    print(
        f"Successfully loaded {len(df)} rows into "
        "staging.payment_summary"
    )


# ==========================================================
# MAIN
# ==========================================================

def run_load():

    connection = create_connection()

    try:

        load_ecommerce_sales(connection)

        load_payment_summary(connection)

        print("\n===================================")
        print("DATABASE LOAD COMPLETED")
        print("===================================")

    finally:

        connection.close()

        print("SQL Server connection closed.")


if __name__ == "__main__":

    run_load()
