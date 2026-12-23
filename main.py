import logging
import os
import sys
import time
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parent
SRC_DIR = PROJECT_ROOT / "src"

if str(SRC_DIR) not in sys.path:
    sys.path.insert(0, str(SRC_DIR))

os.chdir(PROJECT_ROOT)

from extract import extract_data
from load_sql import run_load
from transform import run_transform
from validate import validate_transformed_data


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger("pipeline")


def run_stage(stage_name, func, *args, **kwargs):
    logger.info("Starting stage: %s", stage_name)
    started = time.perf_counter()
    try:
        result = func(*args, **kwargs)
    except Exception:
        elapsed = time.perf_counter() - started
        logger.exception(
            "Stage %s failed after %.2f seconds",
            stage_name,
            elapsed,
        )
        raise

    elapsed = time.perf_counter() - started
    logger.info(
        "Finished stage: %s in %.2f seconds",
        stage_name,
        elapsed,
    )
    return result


def main():
    pipeline_started = time.perf_counter()
    logger.info("Starting ETL pipeline")

    extracted = run_stage("extract", extract_data)
    orders, order_items, customers, products, payments = extracted

    sales_df, payments_df = run_stage(
        "transform",
        run_transform,
        orders,
        order_items,
        customers,
        products,
        payments,
    )

    run_stage(
        "validate",
        validate_transformed_data,
        sales_df,
        payments_df,
    )

    run_stage("load_sql", run_load)

    total_elapsed = time.perf_counter() - pipeline_started
    logger.info(
        "ETL pipeline completed successfully in %.2f seconds",
        total_elapsed,
    )


if __name__ == "__main__":
    main()
