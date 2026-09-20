import pandas as pd

orders = pd.read_csv("data/raw/olist_orders_dataset.csv")
order_items = pd.read_csv("data/raw/olist_order_items_dataset.csv")
customers = pd.read_csv("data/raw/olist_customers_dataset.csv")
products = pd.read_csv("data/raw/olist_products_dataset.csv")
payments = pd.read_csv("data/raw/olist_order_payments_dataset.csv")

print("Orders:")
print(orders.head())

print("\nOrder Items:")
print(order_items.head())

print("\nCustomers:")
print(customers.head())

print("\nProducts:")
print(products.head())

print("\nPayments:")
print(payments.head())

print("\nDATASET SIZES")

print("Orders:", orders.shape)
print("Order Items:", order_items.shape)
print("Customers:", customers.shape)
print("Products:", products.shape)
print("Payments:", payments.shape)

print("\nMISSING VALUES")

print("\nOrders:")
print(orders.isnull().sum())

print("\nOrder Items:")
print(order_items.isnull().sum())

print("\nCustomers:")
print(customers.isnull().sum())

print("\nProducts:")
print(products.isnull().sum())

print("\nPayments:")
print(payments.isnull().sum())

print("\nDUPLICATES")

print("Orders:", orders.duplicated().sum())
print("Order Items:", order_items.duplicated().sum())
print("Customers:", customers.duplicated().sum())
print("Products:", products.duplicated().sum())
print("Payments:", payments.duplicated().sum())

print("\nORDERS DATA TYPES")
print(orders.dtypes)

print("\nORDER ITEMS DATA TYPES")
print(order_items.dtypes)

print("\nCUSTOMER DATA TYPES")
print(customers.dtypes)

print("\nPRODUCT DATA TYPES")
print(products.dtypes)

print("\nPAYMENT DATA TYPES")
print(payments.dtypes)

orders["order_purchase_timestamp"] = pd.to_datetime(
    orders["order_purchase_timestamp"]
)

print(orders["order_purchase_timestamp"].dtype)
#---------------------------------------------------------------------
#calculating total item value 

order_items["total_item_value"] = (
    order_items["price"] +
    order_items["freight_value"]
)

print(order_items[
    ["price", "freight_value", "total_item_value"]
].head())


