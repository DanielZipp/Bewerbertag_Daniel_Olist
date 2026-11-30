```bash
uv sync --all-groups                # install dependencies (copy .env.example to .env and add your KAGGLE_API_TOKEN)
bash scripts/download_data.sh       # download the Olist dataset into data_raw/
uv run python main.py               # build data_processed/olist.duckdb
```
