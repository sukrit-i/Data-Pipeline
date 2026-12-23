import pandas as pd
import os
from extract import extract_data


# --------------------------------------------------
# 1. TRANSFORM ORDERS
# --------------------------------------------------

def transform_orders(orders):

    # Convert date columns from strings to datetime
    date_columns = [
        "order_purchase_timestamp",
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "order_estimated_delivery_date"
    ]

    for column in date_columns:
        orders[column] = pd.to_datetime(
            orders[column],
            errors="coerce"
        )

    # Calculate actual delivery time in days
    orders["delivery_days"] = (
        orders["order_delivered_customer_date"]
        - orders["order_purchase_timestamp"]
    ).dt.days

    # Identify late deliveries
    orders["is_late"] = (
        orders["order_delivered_customer_date"]
        > orders["order_estimated_delivery_date"]
    )

    return orders


# --------------------------------------------------
# 2. TRANSFORM ORDER ITEMS
# --------------------------------------------------

def transform_order_items(order_items):

    # Convert shipping date to datetime
    order_items["shipping_limit_date"] = pd.to_datetime(
        order_items["shipping_limit_date"],
        errors="coerce"
    )

    # Calculate total value of each order item
    order_items["total_item_value"] = (
        order_items["price"]
        + order_items["freight_value"]
    )

    return order_items


# --------------------------------------------------
# 3. TRANSFORM PRODUCTS
# --------------------------------------------------

def transform_products(products):

    # Handle missing product categories
    products["product_category_name"] = (
        products["product_category_name"]
        .fillna("unknown")
    )

    return products

# --------------------------------------------------
# 3. TRANSFORM PAYMENTS
# --------------------------------------------------

def transform_payments(payments):

    payments_summary = (
        payments
        .groupby("order_id")
        .agg(
            total_payment_value=("payment_value", "sum"),
            payment_installments=("payment_installments", "max")
        )
        .reset_index()
    )

    return payments_summary


# --------------------------------------------------
# 4. MERGE ORDERS + CUSTOMERS
# --------------------------------------------------

def merge_orders_customers(orders, customers):

    merged = orders.merge(
        customers,
        on="customer_id",
        how="left"
    )

    return merged


# --------------------------------------------------
# 5. MERGE ORDER ITEMS
# --------------------------------------------------

def merge_order_items(orders_customers, order_items):

    merged = orders_customers.merge(
        order_items,
        on="order_id",
        how="left"
    )

    return merged


# --------------------------------------------------
# 6. MERGE PRODUCTS
# --------------------------------------------------

def merge_products(orders_items, products):

    merged = orders_items.merge(
        products,
        on="product_id",
        how="left"
    )

    return merged

# --------------------------------------------------
# 6. Validate payment values 
# --------------------------------------------------

def validate_payment_values(final_merged, payments):

    # Calculate total item value at order level
    order_values = (
        final_merged
        .groupby("order_id")["total_item_value"]
        .sum()
        .reset_index()
    )

    # Merge with payment summary
    validation = order_values.merge(
        payments,
        on="order_id",
        how="inner"
    )

    # Calculate difference
    validation["payment_difference"] = (
        validation["total_payment_value"]
        - validation["total_item_value"]
    )

    return validation    


def save_processed_data(final_merged, payments):

    os.makedirs("data/processed", exist_ok=True)

    final_merged.to_csv(
        "data/processed/ecommerce_sales.csv",
        index=False
    )

    payments.to_csv(
        "data/processed/payment_summary.csv",
        index=False
    )

    print("\nProcessed data saved successfully.")


def run_transform(orders, order_items, customers, products, payments):
    """Run the existing transform and merge steps, then save outputs."""

    orders = transform_orders(orders)

    order_items = transform_order_items(order_items)

    products = transform_products(products)

    orders_customers = merge_orders_customers(
        orders,
        customers
    )

    orders_items = merge_order_items(
        orders_customers,
        order_items
    )

    final_merged = merge_products(
        orders_items,
        products
    )

    payments = transform_payments(payments)

    save_processed_data(
        final_merged,
        payments
    )

    return final_merged, payments

# --------------------------------------------------
# 7. RUN THE COMPLETE TRANSFORMATION
# --------------------------------------------------

if __name__ == "__main__":

    # ----------------------------------------------
    # Extract raw data
    # ----------------------------------------------

    orders, order_items, customers, products, payments = (
        extract_data()
    )

    print("Raw data loaded successfully.")

    # ----------------------------------------------
    # Transform individual datasets
    # ----------------------------------------------

    orders = transform_orders(orders)

    order_items = transform_order_items(order_items)

    products = transform_products(products)

    # ----------------------------------------------
    # Merge Orders + Customers
    # ----------------------------------------------

    orders_customers = merge_orders_customers(
        orders,
        customers
    )

    print("\nOrders + Customers:")
    print(orders_customers.shape)

    # ----------------------------------------------
    # Merge with Order Items
    # ----------------------------------------------

    orders_items = merge_order_items(
        orders_customers,
        order_items
    )

    print("\nOrders + Customers + Order Items:")
    print(orders_items.shape)

    # ----------------------------------------------
    # Merge with Products
    # ----------------------------------------------

    final_merged = merge_products(
        orders_items,
        products
    )

    print("\nFinal merged dataset:")
    print(final_merged.shape)

    # ----------------------------------------------
    # Display sample
    # ----------------------------------------------

    print("\nFinal merged data:")
    print(final_merged.head())

    # ----------------------------------------------
    # Display important columns
    # ----------------------------------------------

    print("\nImportant columns:")
    print(
        final_merged[
            [
                "order_id",
                "customer_id",
                "customer_city",
                "customer_state",
                "product_id",
                "product_category_name",
                "price",
                "freight_value",
                "total_item_value"
            ]
        ].head()
    )

    # --------------------------------------------------
    # 8. VALIDATE MERGES
    # --------------------------------------------------

    print("\n========== MERGE VALIDATION ==========")

    # Number of unique orders in original orders table
    print(
        "Unique orders in orders table:",
        orders["order_id"].nunique()
    )

    # Number of unique orders in order items
    print(
        "Unique orders in order items:",
        order_items["order_id"].nunique()
    )

    # Number of unique orders after merging
    print(
        "Unique orders in final dataset:",
        final_merged["order_id"].nunique()
    )

    # Number of product items
    print(
        "Rows in order items:",
        len(order_items)
    )

    print(
        "Rows in final dataset:",
        len(final_merged)
    )

    print("\n========== PRODUCT KEY CHECK ==========")

    print(
        "Duplicate product IDs:",
        products["product_id"].duplicated().sum()
    )

    print("\n========== ORDER ITEM MATCH CHECK ==========")

    print(
        "Order items rows:",
        len(order_items)
    )

    print(
        "Final merged rows:",
        len(final_merged)
    )

    payments = transform_payments(payments)

    print("\nPayment summary:")
    print(payments.head())

    print("\nPayment summary shape:")
    print(payments.shape)

    payment_validation = validate_payment_values(
        final_merged,
        payments
    )

    print("\nPayment validation:")
    print(payment_validation.head())

    print(
        "\nOrders where payment and item totals differ:",
        (
            payment_validation["payment_difference"]
            .abs() > 0.01
        ).sum()
    )

    save_processed_data(
        final_merged,
        payments
    )
