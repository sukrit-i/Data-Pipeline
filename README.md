# E-Commerce Data Pipeline

An end-to-end data pipeline to extract, transform, and load (ETL) E-Commerce datasets (Olist) into a SQL Server Data Warehouse for analysis.

## Project Structure

- `data/`: Contains raw datasets and processed outputs (ignored by git to prevent large uploads).
- `src/`: Python source code.
  - `explore_data.py`: Initial data exploration and profiling.
  - `extract.py`: Reads the raw CSV datasets into Pandas DataFrames.
  - `transform.py`: Cleans, standardizes, and merges the datasets (orders, order items, products, customers, payments).
  - `validate.py`: Checks the transformed DataFrames before they are loaded.
  - `load_sql.py`: Loads the transformed staging data into a SQL Server Database (`EcommerceDW`).
- `main.py`: Runs the full pipeline: extract → transform → validate → load.
- `sql/01_star_schema.sql`: Builds the EcommerceDW star schema from the staging tables.
- `sql/02_analytics.sql`: Example business queries against the star schema.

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
   - Copy `.env.example` to `.env` and set `DB_SERVER`, `DB_NAME`, `DB_DRIVER`, `DB_USER`, and `DB_PASSWORD`.
   - Leave `DB_USER` and `DB_PASSWORD` empty to use local Windows Authentication.

## Usage

Run the full pipeline from the project root:
```bash
python main.py
```

Or run the original stages separately:
```bash
python src/transform.py
python src/load_sql.py
```

After staging data is loaded, build the warehouse and run analytics in SQL Server:
```bash
sqlcmd -S localhost -d EcommerceDW -i sql/01_star_schema.sql
sqlcmd -S localhost -d EcommerceDW -i sql/02_analytics.sql
```
