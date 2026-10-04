# E-Commerce Data Pipeline

An end-to-end data pipeline to extract, transform, and load (ETL) E-Commerce datasets (Olist) into a SQL Server Data Warehouse for analysis.

## Project Structure

- `data/`: Contains raw datasets and processed outputs (ignored by git to prevent large uploads).
- `src/`: Python source code.
  - `explore_data.py`: Initial data exploration and profiling.
  - `extract.py`: Reads the raw CSV datasets into Pandas DataFrames.
  - `transform.py`: Cleans, standardizes, and merges the datasets (orders, order items, products, customers, payments).
  - `load_sql.py`: Loads the transformed staging data into a SQL Server Database (`EcommerceDW`).

## Setup Instructions

1. **Clone the repository:**
   ```bash
   git clone https://github.com/sukrit-i/Data-Pipeline.git
   cd Data-Pipeline
   ```

2. **Create a virtual environment & install dependencies:**
   ```bash
   python -m venv venv
   venv\Scripts\activate
   pip install -r requirements.txt
   ```

3. **Data Preparation:**
   Ensure the Olist datasets are placed in the `data/raw/` directory.

4. **Database Configuration:**
   - Create a SQL Server database named `EcommerceDW` locally.
   - Adjust the connection string inside `src/load_sql.py` if your SQL Server is hosted remotely or requires authentication.

## Usage

Run the data transformation and load pipeline using:
```bash
python src/transform.py
python src/load_sql.py
```
