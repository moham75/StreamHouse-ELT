import csv
from pathlib import Path

import psycopg2
from psycopg2 import sql


datasets = Path(__file__).parent / "datasets"
tables = ["customers", "merchants", "products", "orders", "order_items", "payments", "refunds", "events"]


def load_table(cursor, table):
    # Load into a temp table so rerunning the exporter keeps any changes in Postgres.
    target = sql.Identifier("public", table)
    cursor.execute(sql.SQL("CREATE TEMP TABLE batch (LIKE {}) ON COMMIT DROP").format(target))

    with (datasets / f"{table}.csv").open(encoding="utf-8", newline="") as file:
        columns = sql.SQL(", ").join(map(sql.Identifier, next(csv.reader(file))))
        cursor.copy_expert(sql.SQL("COPY batch ({}) FROM STDIN WITH CSV").format(columns), file)

    cursor.execute(sql.SQL("INSERT INTO {} SELECT * FROM batch ON CONFLICT DO NOTHING").format(target))
    print(f"{table}: {cursor.rowcount} rows inserted", flush=True)


if __name__ == "__main__":
    conn = psycopg2.connect("")
    try:
        for table in tables:
            with conn, conn.cursor() as cursor:
                load_table(cursor, table)
    finally:
        conn.close()
