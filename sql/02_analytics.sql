/*
    EcommerceDW analytics queries
    -----------------------------
    These queries use only columns created in sql/01_star_schema.sql.

    Notes from the transformed source data:
      - Revenue is total_item_value on fact_order_items (price + freight_value).
      - Repeat customers are identified by dim_customers.customer_unique_id.
        customer_id is unique per order in this extract.
      - staging.payment_summary and dim_payments have no payment_type column,
        so payment mix is reported by payment_installments.
      - Delivery delay is measured only for rows with a customer delivery date.
*/

USE EcommerceDW;
GO

SET LANGUAGE us_english;
GO

/* 1. Monthly revenue trend */
SELECT
    d.calendar_year,
    d.month_number,
    d.month_name,
    d.year_month,
    COUNT(DISTINCT f.order_id) AS order_count,
    COUNT(*) AS order_item_rows,
    SUM(f.total_item_value) AS item_revenue,
    SUM(f.price) AS item_price_total,
    SUM(f.freight_value) AS freight_total
FROM dw.fact_order_items AS f
INNER JOIN dw.dim_date AS d
    ON d.date_key = f.date_key
GROUP BY
    d.calendar_year,
    d.month_number,
    d.month_name,
    d.year_month
ORDER BY
    d.calendar_year,
    d.month_number;
GO

/* 2. Top product categories by revenue */
SELECT TOP (15)
    p.product_category_name,
    COUNT(*) AS order_item_rows,
    COUNT(DISTINCT f.order_id) AS order_count,
    SUM(f.total_item_value) AS item_revenue,
    AVG(f.price) AS avg_item_price
FROM dw.fact_order_items AS f
INNER JOIN dw.dim_products AS p
    ON p.product_key = f.product_key
WHERE f.total_item_value IS NOT NULL
  AND p.product_id <> 'UNKNOWN'
GROUP BY
    p.product_category_name
ORDER BY
    item_revenue DESC;
GO

/* 3. Average delivery delay by customer state */
SELECT
    c.customer_state,
    COUNT(*) AS delivered_item_rows,
    COUNT(DISTINCT f.order_id) AS delivered_orders,
    AVG(CAST(f.delivery_days AS DECIMAL(10, 2))) AS avg_delivery_days,
    AVG(
        CAST(
            DATEDIFF(
                DAY,
                f.order_estimated_delivery_date,
                f.order_delivered_customer_date
            ) AS DECIMAL(10, 2)
        )
    ) AS avg_delay_vs_estimate_days,
    AVG(CAST(f.is_late AS DECIMAL(10, 4))) AS late_delivery_rate
FROM dw.fact_order_items AS f
INNER JOIN dw.dim_customers AS c
    ON c.customer_key = f.customer_key
WHERE f.order_delivered_customer_date IS NOT NULL
  AND c.customer_unique_id <> 'UNKNOWN'
GROUP BY
    c.customer_state
ORDER BY
    avg_delay_vs_estimate_days DESC;
GO

/* 4. Payment installment breakdown
      payment_type is not present in the transformed payments DataFrame. */
SELECT
    p.payment_installments,
    COUNT(*) AS order_count,
    SUM(p.total_payment_value) AS total_payment_value,
    AVG(p.total_payment_value) AS avg_payment_value
FROM dw.dim_payments AS p
WHERE p.order_id <> 'UNKNOWN'
GROUP BY
    p.payment_installments
ORDER BY
    p.payment_installments;
GO

/* 5. Repeat customer rate */
WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT f.order_id) AS order_count
    FROM dw.fact_order_items AS f
    INNER JOIN dw.dim_customers AS c
        ON c.customer_key = f.customer_key
    WHERE c.customer_unique_id <> 'UNKNOWN'
    GROUP BY
        c.customer_unique_id
)
SELECT
    COUNT(*) AS total_customers,
    SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) AS repeat_customers,
    SUM(CASE WHEN order_count = 1 THEN 1 ELSE 0 END) AS one_time_customers,
    CAST(
        SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) AS DECIMAL(12, 4)
    ) / COUNT(*) AS repeat_customer_rate
FROM customer_orders;
GO
