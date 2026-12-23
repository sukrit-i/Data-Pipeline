# E-Commerce Data Pipeline

A Data Engineering case study that loads Olist e-commerce CSVs through a Python ETL pipeline into SQL Server (`EcommerceDW`), then models the warehouse as a star schema for analytics.

## Overview & Architecture

`main.py` runs extract, transform, validate, and staging load. `sql/01_star_schema.sql` builds the `dw` star schema from the staging tables. `sql/02_analytics.sql` queries that schema. Power BI is the reporting layer for the warehouse.

```mermaid
flowchart LR
    raw["Olist Raw CSVs"] --> etl["Python ETL<br/>Extract, Transform, Validate"]
    etl --> staging["SQL Server Staging<br/>staging.ecommerce_sales<br/>staging.payment_summary"]
    staging --> star["Star Schema<br/>dw.*"]
    star --> pbi["Power BI"]
```

| Stage | Implementation |
| --- | --- |
| Extract | `src/extract.py` reads orders, order items, customers, products, and payments from `data/raw/`. |
| Transform | `src/transform.py` standardizes dates, computes `delivery_days`, `is_late`, and `total_item_value`, fills missing product categories, aggregates payments by `order_id`, and merges the sales tables. |
| Validate | `src/validate.py` checks column counts, logs row counts, rejects null primary keys, and flags duplicate rows. |
| Load | `src/load_sql.py` inserts the processed CSVs into `staging.ecommerce_sales` and `staging.payment_summary`. |
| Warehouse | `sql/01_star_schema.sql` creates and populates `dw.dim_customers`, `dw.dim_products`, `dw.dim_date`, `dw.dim_payments`, and `dw.fact_order_items`. |
| Analytics | `sql/02_analytics.sql` runs monthly revenue, category revenue, delivery delay by state, payment installment, and repeat-customer queries. |

## Data Model (Star Schema)

`dw.fact_order_items` is at the sales grain of one row per `staging.ecommerce_sales` record. Surrogate keys join the fact table to the four dimensions.

```mermaid
erDiagram
    dw_dim_customers ||--o{ dw_fact_order_items : customer_key
    dw_dim_products ||--o{ dw_fact_order_items : product_key
    dw_dim_date ||--o{ dw_fact_order_items : date_key
    dw_dim_payments ||--o{ dw_fact_order_items : payment_key

    dw_dim_customers {
        int customer_key PK
        varchar customer_unique_id UK
        int customer_zip_code_prefix
        varchar customer_city
        char customer_state
    }

    dw_dim_products {
        int product_key PK
        varchar product_id UK
        varchar product_category_name
        int product_name_lenght
        int product_description_lenght
        int product_photos_qty
        decimal product_weight_g
        decimal product_length_cm
        decimal product_height_cm
        decimal product_width_cm
    }

    dw_dim_date {
        int date_key PK
        date full_date UK
        smallint calendar_year
        tinyint calendar_quarter
        tinyint month_number
        varchar month_name
        tinyint day_of_month
        tinyint day_of_week
        varchar day_name
        bit is_weekend
        char year_month
    }

    dw_dim_payments {
        int payment_key PK
        varchar order_id UK
        decimal total_payment_value
        int payment_installments
    }

    dw_fact_order_items {
        int fact_order_item_key PK
        varchar order_item_bk UK
        varchar order_id
        int order_item_id
        varchar customer_id
        varchar seller_id
        int customer_key FK
        int product_key FK
        int date_key FK
        int payment_key FK
        varchar order_status
        datetime2 order_purchase_timestamp
        datetime2 order_approved_at
        datetime2 order_delivered_carrier_date
        datetime2 order_delivered_customer_date
        datetime2 order_estimated_delivery_date
        datetime2 shipping_limit_date
        decimal delivery_days
        bit is_late
        decimal price
        decimal freight_value
        decimal total_item_value
    }
```

## Verified Pipeline Output & Data Quality

These figures were checked against the processed CSVs, `src/validate.py`, and a SQL Server load of the staging and warehouse tables.

| Object | Verified result |
| --- | --- |
| `staging.ecommerce_sales` | 113,425 order-item rows × 29 columns, including 775 orders with no items. 0 null `order_id` / `customer_id` values. 0 duplicate rows. |
| `staging.payment_summary` | 99,440 order-level rows × 3 columns (`order_id`, `total_payment_value`, `payment_installments`). 0 null `order_id` values. 0 duplicate rows. |
| `dw.fact_order_items` | Re-running `sql/01_star_schema.sql` keeps 113,425 rows. |
| Repeat customer rate | `sql/02_analytics.sql` reports 3.12% (2,997 of 96,096 unique customers). |

## Key Engineering Decisions

**Staging-to-warehouse separation.** Python writes cleaned files into `staging.ecommerce_sales` and `staging.payment_summary`. The star schema is built afterward in SQL Server from those staging tables, so warehouse modeling stays independent of the CSV load.

**`dim_customers` keyed on `customer_unique_id`.** In this extract, `customer_id` is unique per order. `customer_unique_id` identifies the same customer across orders, which is the key used for the repeat-customer query. Dimension attributes are taken from the latest order for that `customer_unique_id`.

**Idempotent warehouse loads.** Dimension tables are populated with `MERGE`. `dw.fact_order_items` inserts only rows whose `order_item_bk` is not already present (`INSERT ... WHERE NOT EXISTS`). Re-running `sql/01_star_schema.sql` does not duplicate fact rows.

**Environment-based database configuration.** Copy `.env.example` to `.env` and set `DB_SERVER`, `DB_NAME`, `DB_DRIVER`, `DB_USER`, and `DB_PASSWORD`. `src/load_sql.py` reads those values with `python-dotenv`. Empty `DB_USER` and `DB_PASSWORD` use Windows Authentication (`Trusted_Connection=yes`).

## Setup & Execution

1. Clone the repository and install dependencies:

   ```bash
   git clone https://github.com/sukrit-i/Data-Pipeline.git
   cd Data-Pipeline
   python -m venv venv
   venv\Scripts\activate
   pip install -r requirements.txt
   ```

2. Place the Olist CSVs used by `src/extract.py` in `data/raw/`:
   - `olist_orders_dataset.csv`
   - `olist_order_items_dataset.csv`
   - `olist_customers_dataset.csv`
   - `olist_products_dataset.csv`
   - `olist_order_payments_dataset.csv`

3. Copy `.env.example` to `.env` and set the SQL Server connection parameters. Leave `DB_USER` and `DB_PASSWORD` empty for local Windows Authentication.

4. Install ODBC Driver 18 for SQL Server, then run the Python pipeline from the project root:

   ```bash
   python main.py
   ```

5. Build the star schema and run the analytics queries:

   ```bash
   sqlcmd -S localhost -d EcommerceDW -i sql/01_star_schema.sql
   sqlcmd -S localhost -d EcommerceDW -i sql/02_analytics.sql
   ```

## Power BI Dashboard

![Dashboard overview](docs/images/dashboard-overview.png)
