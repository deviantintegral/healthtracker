# Extracts the Canadian rows of the pinned Open Food Facts Parquet dump
# (Hugging Face openfoodfacts/product-database, food.parquet) as JSON Lines
# for ReferenceFoodsGenerator's --barcodes mode, which runs it:
#
#     uv run -q --no-project --with duckdb==1.4.2 python -I \
#         Scripts/extract-openfoodfacts.py FOOD.parquet OUTPUT.jsonl
#
# It only projects the columns the generator reads and keeps rows whose
# countries_tags include en:canada, ordered by code. Every other rule
# (obsolete, energy, data-quality errors, GTINs, at least one unique scan)
# is in Swift (ReferenceFoodSources' OpenFoodFactsMapper), where it's
# tested.
#
# Nutriment values are float32 in the dump. They're written as strings in
# their shortest float text (DuckDB's FLOAT to VARCHAR cast), so a
# published 3.6 stays "3.6" instead of 3.5999999046325684.
#
# DuckDB (MIT) is a generator-time tool only; nothing here ships in the app.

import sys

import duckdb

source, output = sys.argv[1], sys.argv[2]
connection = duckdb.connect()
connection.execute("SET preserve_insertion_order = true")
connection.execute(
    """
    COPY (
      SELECT
        code,
        product_name,
        brands,
        quantity,
        product_quantity,
        product_quantity_unit,
        serving_size,
        serving_quantity,
        obsolete,
        countries_tags,
        data_quality_errors_tags,
        unique_scans_n,
        [
          {'name': n.name, '100g': CAST(n."100g" AS VARCHAR)}
          FOR n IN nutriments IF n."100g" IS NOT NULL
        ] AS nutriments
      FROM read_parquet(?)
      WHERE list_contains(countries_tags, 'en:canada')
      ORDER BY code
    ) TO '"""
    + output.replace("'", "''")
    + "' (FORMAT json)",
    [source],
)
count = connection.execute("SELECT count(*) FROM read_json(?)", [output]).fetchone()[0]
print(f"Extracted {count} Canadian rows to {output}")
