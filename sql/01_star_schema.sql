/*
    EcommerceDW star schema
    -----------------------
    Source staging tables loaded by src/load_sql.py:
      staging.ecommerce_sales   -- 29 columns from the transformed sales DataFrame
      staging.payment_summary   -- 3 columns from the transformed payments DataFrame

    Sales grain is one row per order item. The transformed dataset has 113,425 rows,
    including 775 orders with no items (order_item_id / product_id are NULL).

    customer_id is unique per order in this extract. The durable customer identifier
    is customer_unique_id, which is stored on dim_customers.

    staging.payment_summary has no payment_type / payment method column. dim_payments
    therefore stores total_payment_value and payment_installments only.

    Run after staging tables are loaded. Safe to re-run: dimensions use MERGE and
    the fact table inserts only rows that do not already exist.
*/

IF DB_ID(N'EcommerceDW') IS NULL
BEGIN
    CREATE DATABASE EcommerceDW;
END
GO

USE EcommerceDW;
GO

SET LANGUAGE us_english;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'staging')
    EXEC(N'CREATE SCHEMA staging');
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'dw')
    EXEC(N'CREATE SCHEMA dw');
GO

/* ------------------------------------------------------------------
   Staging tables (created only when missing; load_sql.py inserts here)
   ------------------------------------------------------------------ */

IF OBJECT_ID(N'staging.ecommerce_sales', N'U') IS NULL
BEGIN
    CREATE TABLE staging.ecommerce_sales (
        order_id                        VARCHAR(32)     NOT NULL,
        customer_id                     VARCHAR(32)     NOT NULL,
        order_status                    VARCHAR(20)     NOT NULL,
        order_purchase_timestamp        DATETIME2(0)    NOT NULL,
        order_approved_at               DATETIME2(0)    NULL,
        order_delivered_carrier_date    DATETIME2(0)    NULL,
        order_delivered_customer_date   DATETIME2(0)    NULL,
        order_estimated_delivery_date   DATETIME2(0)    NOT NULL,
        delivery_days                   DECIMAL(10, 2)  NULL,
        is_late                         BIT             NOT NULL,
        customer_unique_id              VARCHAR(32)     NOT NULL,
        customer_zip_code_prefix        INT             NOT NULL,
        customer_city                   VARCHAR(50)     NOT NULL,
        customer_state                  CHAR(2)         NOT NULL,
        order_item_id                   INT             NULL,
        product_id                      VARCHAR(32)     NULL,
        seller_id                       VARCHAR(32)     NULL,
        shipping_limit_date             DATETIME2(0)    NULL,
        price                           DECIMAL(12, 2)  NULL,
        freight_value                   DECIMAL(12, 2)  NULL,
        total_item_value                DECIMAL(12, 2)  NULL,
        product_category_name           VARCHAR(60)     NULL,
        product_name_lenght             INT             NULL,
        product_description_lenght      INT             NULL,
        product_photos_qty              INT             NULL,
        product_weight_g                DECIMAL(12, 2)  NULL,
        product_length_cm               DECIMAL(12, 2)  NULL,
        product_height_cm               DECIMAL(12, 2)  NULL,
        product_width_cm                DECIMAL(12, 2)  NULL
    );
END
GO

IF OBJECT_ID(N'staging.payment_summary', N'U') IS NULL
BEGIN
    CREATE TABLE staging.payment_summary (
        order_id                VARCHAR(32)     NOT NULL,
        total_payment_value     DECIMAL(12, 2)  NOT NULL,
        payment_installments    INT             NOT NULL
    );
END
GO

/* ------------------------------------------------------------------
   Dimensions
   ------------------------------------------------------------------ */

IF OBJECT_ID(N'dw.dim_customers', N'U') IS NULL
BEGIN
    CREATE TABLE dw.dim_customers (
        customer_key                INT             IDENTITY(1, 1) NOT NULL,
        customer_unique_id          VARCHAR(32)     NOT NULL,
        customer_zip_code_prefix    INT             NULL,
        customer_city               VARCHAR(50)     NULL,
        customer_state              CHAR(2)         NULL,
        CONSTRAINT PK_dim_customers PRIMARY KEY (customer_key),
        CONSTRAINT UQ_dim_customers_unique_id UNIQUE (customer_unique_id)
    );
END
GO

IF OBJECT_ID(N'dw.dim_products', N'U') IS NULL
BEGIN
    CREATE TABLE dw.dim_products (
        product_key                 INT             IDENTITY(1, 1) NOT NULL,
        product_id                  VARCHAR(32)     NOT NULL,
        product_category_name       VARCHAR(60)     NULL,
        product_name_lenght         INT             NULL,
        product_description_lenght  INT             NULL,
        product_photos_qty          INT             NULL,
        product_weight_g            DECIMAL(12, 2)  NULL,
        product_length_cm           DECIMAL(12, 2)  NULL,
        product_height_cm           DECIMAL(12, 2)  NULL,
        product_width_cm            DECIMAL(12, 2)  NULL,
        CONSTRAINT PK_dim_products PRIMARY KEY (product_key),
        CONSTRAINT UQ_dim_products_product_id UNIQUE (product_id)
    );
END
GO

IF OBJECT_ID(N'dw.dim_date', N'U') IS NULL
BEGIN
    CREATE TABLE dw.dim_date (
        date_key        INT             NOT NULL,
        full_date       DATE            NOT NULL,
        calendar_year   SMALLINT        NOT NULL,
        calendar_quarter TINYINT        NOT NULL,
        month_number    TINYINT         NOT NULL,
        month_name      VARCHAR(9)      NOT NULL,
        day_of_month    TINYINT         NOT NULL,
        day_of_week     TINYINT         NOT NULL,
        day_name        VARCHAR(9)      NOT NULL,
        is_weekend      BIT             NOT NULL,
        year_month      CHAR(7)         NOT NULL,
        CONSTRAINT PK_dim_date PRIMARY KEY (date_key),
        CONSTRAINT UQ_dim_date_full_date UNIQUE (full_date)
    );
END
GO

IF OBJECT_ID(N'dw.dim_payments', N'U') IS NULL
BEGIN
    CREATE TABLE dw.dim_payments (
        payment_key             INT             IDENTITY(1, 1) NOT NULL,
        order_id                VARCHAR(32)     NOT NULL,
        total_payment_value     DECIMAL(12, 2)  NULL,
        payment_installments    INT             NULL,
        CONSTRAINT PK_dim_payments PRIMARY KEY (payment_key),
        CONSTRAINT UQ_dim_payments_order_id UNIQUE (order_id)
    );
END
GO

/* ------------------------------------------------------------------
   Fact table: one row per staging.ecommerce_sales row
   ------------------------------------------------------------------ */

IF OBJECT_ID(N'dw.fact_order_items', N'U') IS NULL
BEGIN
    CREATE TABLE dw.fact_order_items (
        fact_order_item_key             INT             IDENTITY(1, 1) NOT NULL,
        order_item_bk                   VARCHAR(40)     NOT NULL,
        order_id                        VARCHAR(32)     NOT NULL,
        order_item_id                   INT             NULL,
        customer_id                     VARCHAR(32)     NOT NULL,
        seller_id                       VARCHAR(32)     NULL,
        customer_key                    INT             NOT NULL,
        product_key                     INT             NOT NULL,
        date_key                        INT             NOT NULL,
        payment_key                     INT             NOT NULL,
        order_status                    VARCHAR(20)     NOT NULL,
        order_purchase_timestamp        DATETIME2(0)    NOT NULL,
        order_approved_at               DATETIME2(0)    NULL,
        order_delivered_carrier_date    DATETIME2(0)    NULL,
        order_delivered_customer_date   DATETIME2(0)    NULL,
        order_estimated_delivery_date   DATETIME2(0)    NOT NULL,
        shipping_limit_date             DATETIME2(0)    NULL,
        delivery_days                   DECIMAL(10, 2)  NULL,
        is_late                         BIT             NOT NULL,
        price                           DECIMAL(12, 2)  NULL,
        freight_value                   DECIMAL(12, 2)  NULL,
        total_item_value                DECIMAL(12, 2)  NULL,
        CONSTRAINT PK_fact_order_items PRIMARY KEY (fact_order_item_key),
        CONSTRAINT UQ_fact_order_items_bk UNIQUE (order_item_bk),
        CONSTRAINT FK_fact_order_items_customer
            FOREIGN KEY (customer_key) REFERENCES dw.dim_customers (customer_key),
        CONSTRAINT FK_fact_order_items_product
            FOREIGN KEY (product_key) REFERENCES dw.dim_products (product_key),
        CONSTRAINT FK_fact_order_items_date
            FOREIGN KEY (date_key) REFERENCES dw.dim_date (date_key),
        CONSTRAINT FK_fact_order_items_payment
            FOREIGN KEY (payment_key) REFERENCES dw.dim_payments (payment_key)
    );

    CREATE INDEX IX_fact_order_items_customer_key
        ON dw.fact_order_items (customer_key);
    CREATE INDEX IX_fact_order_items_product_key
        ON dw.fact_order_items (product_key);
    CREATE INDEX IX_fact_order_items_date_key
        ON dw.fact_order_items (date_key);
    CREATE INDEX IX_fact_order_items_payment_key
        ON dw.fact_order_items (payment_key);
    CREATE INDEX IX_fact_order_items_order_id
        ON dw.fact_order_items (order_id);
END
GO

/* ------------------------------------------------------------------
   Unknown members so fact foreign keys stay valid
   ------------------------------------------------------------------ */

IF NOT EXISTS (
    SELECT 1 FROM dw.dim_customers WHERE customer_unique_id = 'UNKNOWN'
)
BEGIN
    INSERT INTO dw.dim_customers (
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state
    )
    VALUES ('UNKNOWN', NULL, 'unknown', 'NA');
END
GO

IF NOT EXISTS (
    SELECT 1 FROM dw.dim_products WHERE product_id = 'UNKNOWN'
)
BEGIN
    INSERT INTO dw.dim_products (
        product_id,
        product_category_name
    )
    VALUES ('UNKNOWN', 'unknown');
END
GO

IF NOT EXISTS (
    SELECT 1 FROM dw.dim_payments WHERE order_id = 'UNKNOWN'
)
BEGIN
    INSERT INTO dw.dim_payments (
        order_id,
        total_payment_value,
        payment_installments
    )
    VALUES ('UNKNOWN', NULL, NULL);
END
GO

/* ------------------------------------------------------------------
   Populate dim_date from order timestamps
   ------------------------------------------------------------------ */

DECLARE @min_date DATE;
DECLARE @max_date DATE;

SELECT
    @min_date = MIN(d),
    @max_date = MAX(d)
FROM (
    SELECT CAST(order_purchase_timestamp AS DATE) AS d
    FROM staging.ecommerce_sales
    UNION ALL
    SELECT CAST(order_approved_at AS DATE)
    FROM staging.ecommerce_sales
    WHERE order_approved_at IS NOT NULL
    UNION ALL
    SELECT CAST(order_delivered_carrier_date AS DATE)
    FROM staging.ecommerce_sales
    WHERE order_delivered_carrier_date IS NOT NULL
    UNION ALL
    SELECT CAST(order_delivered_customer_date AS DATE)
    FROM staging.ecommerce_sales
    WHERE order_delivered_customer_date IS NOT NULL
    UNION ALL
    SELECT CAST(order_estimated_delivery_date AS DATE)
    FROM staging.ecommerce_sales
    UNION ALL
    SELECT CAST(shipping_limit_date AS DATE)
    FROM staging.ecommerce_sales
    WHERE shipping_limit_date IS NOT NULL
) AS order_dates;

IF @min_date IS NULL
BEGIN
    SET @min_date = '2016-09-01';
    SET @max_date = '2020-04-30';
END

;WITH n AS (
    SELECT TOP (DATEDIFF(DAY, @min_date, @max_date) + 1)
        ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
    FROM sys.all_objects AS a
    CROSS JOIN sys.all_objects AS b
),
calendar AS (
    SELECT DATEADD(DAY, n.n, @min_date) AS full_date
    FROM n
)
MERGE dw.dim_date AS tgt
USING (
    SELECT
        CONVERT(INT, CONVERT(CHAR(8), full_date, 112)) AS date_key,
        full_date,
        CAST(YEAR(full_date) AS SMALLINT) AS calendar_year,
        CAST(DATEPART(QUARTER, full_date) AS TINYINT) AS calendar_quarter,
        CAST(MONTH(full_date) AS TINYINT) AS month_number,
        DATENAME(MONTH, full_date) AS month_name,
        CAST(DAY(full_date) AS TINYINT) AS day_of_month,
        CAST(DATEPART(WEEKDAY, full_date) AS TINYINT) AS day_of_week,
        DATENAME(WEEKDAY, full_date) AS day_name,
        CASE
            WHEN DATENAME(WEEKDAY, full_date) IN ('Saturday', 'Sunday') THEN CAST(1 AS BIT)
            ELSE CAST(0 AS BIT)
        END AS is_weekend,
        CONVERT(CHAR(7), full_date, 126) AS year_month
    FROM calendar
) AS src
    ON tgt.date_key = src.date_key
WHEN NOT MATCHED BY TARGET THEN
    INSERT (
        date_key,
        full_date,
        calendar_year,
        calendar_quarter,
        month_number,
        month_name,
        day_of_month,
        day_of_week,
        day_name,
        is_weekend,
        year_month
    )
    VALUES (
        src.date_key,
        src.full_date,
        src.calendar_year,
        src.calendar_quarter,
        src.month_number,
        src.month_name,
        src.day_of_month,
        src.day_of_week,
        src.day_name,
        src.is_weekend,
        src.year_month
    );
GO

/* ------------------------------------------------------------------
   Populate dimensions from staging
   ------------------------------------------------------------------ */

;WITH latest_customer AS (
    SELECT
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state,
        ROW_NUMBER() OVER (
            PARTITION BY customer_unique_id
            ORDER BY order_purchase_timestamp DESC, order_id DESC
        ) AS rn
    FROM staging.ecommerce_sales
)
MERGE dw.dim_customers AS tgt
USING (
    SELECT
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state
    FROM latest_customer
    WHERE rn = 1
) AS src
    ON tgt.customer_unique_id = src.customer_unique_id
WHEN MATCHED THEN
    UPDATE SET
        tgt.customer_zip_code_prefix = src.customer_zip_code_prefix,
        tgt.customer_city = src.customer_city,
        tgt.customer_state = src.customer_state
WHEN NOT MATCHED BY TARGET THEN
    INSERT (
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state
    )
    VALUES (
        src.customer_unique_id,
        src.customer_zip_code_prefix,
        src.customer_city,
        src.customer_state
    );
GO

;WITH distinct_products AS (
    SELECT
        product_id,
        product_category_name,
        product_name_lenght,
        product_description_lenght,
        product_photos_qty,
        product_weight_g,
        product_length_cm,
        product_height_cm,
        product_width_cm,
        ROW_NUMBER() OVER (
            PARTITION BY product_id
            ORDER BY order_id
        ) AS rn
    FROM staging.ecommerce_sales
    WHERE product_id IS NOT NULL
)
MERGE dw.dim_products AS tgt
USING (
    SELECT
        product_id,
        product_category_name,
        product_name_lenght,
        product_description_lenght,
        product_photos_qty,
        product_weight_g,
        product_length_cm,
        product_height_cm,
        product_width_cm
    FROM distinct_products
    WHERE rn = 1
) AS src
    ON tgt.product_id = src.product_id
WHEN MATCHED THEN
    UPDATE SET
        tgt.product_category_name = src.product_category_name,
        tgt.product_name_lenght = src.product_name_lenght,
        tgt.product_description_lenght = src.product_description_lenght,
        tgt.product_photos_qty = src.product_photos_qty,
        tgt.product_weight_g = src.product_weight_g,
        tgt.product_length_cm = src.product_length_cm,
        tgt.product_height_cm = src.product_height_cm,
        tgt.product_width_cm = src.product_width_cm
WHEN NOT MATCHED BY TARGET THEN
    INSERT (
        product_id,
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
        src.product_id,
        src.product_category_name,
        src.product_name_lenght,
        src.product_description_lenght,
        src.product_photos_qty,
        src.product_weight_g,
        src.product_length_cm,
        src.product_height_cm,
        src.product_width_cm
    );
GO

MERGE dw.dim_payments AS tgt
USING (
    SELECT
        order_id,
        total_payment_value,
        payment_installments
    FROM staging.payment_summary
) AS src
    ON tgt.order_id = src.order_id
WHEN MATCHED THEN
    UPDATE SET
        tgt.total_payment_value = src.total_payment_value,
        tgt.payment_installments = src.payment_installments
WHEN NOT MATCHED BY TARGET THEN
    INSERT (
        order_id,
        total_payment_value,
        payment_installments
    )
    VALUES (
        src.order_id,
        src.total_payment_value,
        src.payment_installments
    );
GO

/* ------------------------------------------------------------------
   Populate fact_order_items without duplicating the sales grain
   ------------------------------------------------------------------ */

INSERT INTO dw.fact_order_items (
    order_item_bk,
    order_id,
    order_item_id,
    customer_id,
    seller_id,
    customer_key,
    product_key,
    date_key,
    payment_key,
    order_status,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_carrier_date,
    order_delivered_customer_date,
    order_estimated_delivery_date,
    shipping_limit_date,
    delivery_days,
    is_late,
    price,
    freight_value,
    total_item_value
)
SELECT
    CONCAT(
        s.order_id,
        '|',
        ISNULL(CONVERT(VARCHAR(10), s.order_item_id), 'NA')
    ) AS order_item_bk,
    s.order_id,
    s.order_item_id,
    s.customer_id,
    s.seller_id,
    ISNULL(c.customer_key, unknown_customer.customer_key) AS customer_key,
    ISNULL(p.product_key, unknown_product.product_key) AS product_key,
    d.date_key,
    ISNULL(pay.payment_key, unknown_payment.payment_key) AS payment_key,
    s.order_status,
    s.order_purchase_timestamp,
    s.order_approved_at,
    s.order_delivered_carrier_date,
    s.order_delivered_customer_date,
    s.order_estimated_delivery_date,
    s.shipping_limit_date,
    s.delivery_days,
    s.is_late,
    s.price,
    s.freight_value,
    s.total_item_value
FROM staging.ecommerce_sales AS s
INNER JOIN dw.dim_date AS d
    ON d.full_date = CAST(s.order_purchase_timestamp AS DATE)
LEFT JOIN dw.dim_customers AS c
    ON c.customer_unique_id = s.customer_unique_id
LEFT JOIN dw.dim_products AS p
    ON p.product_id = s.product_id
LEFT JOIN dw.dim_payments AS pay
    ON pay.order_id = s.order_id
CROSS JOIN (
    SELECT customer_key
    FROM dw.dim_customers
    WHERE customer_unique_id = 'UNKNOWN'
) AS unknown_customer
CROSS JOIN (
    SELECT product_key
    FROM dw.dim_products
    WHERE product_id = 'UNKNOWN'
) AS unknown_product
CROSS JOIN (
    SELECT payment_key
    FROM dw.dim_payments
    WHERE order_id = 'UNKNOWN'
) AS unknown_payment
WHERE NOT EXISTS (
    SELECT 1
    FROM dw.fact_order_items AS f
    WHERE f.order_item_bk = CONCAT(
        s.order_id,
        '|',
        ISNULL(CONVERT(VARCHAR(10), s.order_item_id), 'NA')
    )
);
GO
