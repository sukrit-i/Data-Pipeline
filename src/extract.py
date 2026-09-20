import pandas as pd


def extract_data():
    orders = pd.read_csv(
        "data/raw/olist_orders_dataset.csv"
    )

    order_items = pd.read_csv(
        "data/raw/olist_order_items_dataset.csv"
    )

    customers = pd.read_csv(
        "data/raw/olist_customers_dataset.csv"
    )

    products = pd.read_csv(
        "data/raw/olist_products_dataset.csv"
    )

    payments = pd.read_csv(
        "data/raw/olist_order_payments_dataset.csv"
    )

    return orders, order_items, customers, products, payments


if __name__ == "__main__":
    orders, order_items, customers, products, payments = extract_data()

    print("Data extraction successful!")

    print("Orders:", orders.shape)
    print("Order Items:", order_items.shape)
    print("Customers:", customers.shape)
    print("Products:", products.shape)
    print("Payments:", payments.shape)