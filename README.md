# StreamHouse ELT

I built this project to follow an order from Postgres all the way to ClickHouse. The part I wanted to check was what happens after the order is placed. A payment can fail, the customer can try again, and a refund can come in a few days later.

![Project architecture](docs/architecture.png)

## How the data moves

The Python exporter loads the CSVs into Postgres. You can run it again if the load stops halfway. It skips IDs that already exist, so any changes you made in Postgres stay there.

I used two types of Kafka Connect sources.

- Debezium picks up inserts, updates and deletes on orders, order items and payments.
- JDBC checks customers, merchants, products, refunds and events every minute. It looks for higher IDs, so editing an existing row in these tables won’t send an update.

The sink writes to ClickHouse. For the three Debezium tables, the staging views take the latest version of each ID and filter out deletes. The fact tables rebuild on each run. With this dataset that’s quick, and a refund on an old order still shows up even if the order date hasn’t changed.

## Run it locally

I use Docker Compose and run the commands below from the repo root in Bash or Git Bash. Copy `.env.example` to `.env` and fill in the three blank passwords before starting Docker. Keep this setup local. The Debezium account in the Postgres init script is for this demo only.

If you already have the old ClickHouse tables, use a fresh local stack or migrate them first. The init script only creates missing tables. The new CDC tables use a different engine and need both `cdc_lsn` and `cdc_op`.

### 1. Load the data

```bash
docker compose up -d --build
docker compose logs -f etl
```

The exporter exits once it’s done. On a fresh run you should see 500,000 orders, 1,200,000 order items and 520,000 payments among the eight tables.

### 2. Register the connectors

Once [Kafka Connect](http://localhost:8083/connector-plugins) lists the plugins, run this once on a fresh setup.

```bash
for file in kafka/connectors/postgres*.json kafka/connectors/clickhouse.json
do
  curl -fsS -X POST http://localhost:8083/connectors \
    -H 'Content-Type: application/json' --data-binary "@$file"
done

curl -s 'http://localhost:8083/connectors?expand=status'
```

Check that the tasks are running. I usually open [Kafka UI](http://localhost:8090) and check the sink lag before running dbt. You can also check the order count directly.

```bash
docker compose exec clickhouse clickhouse-client --user streamhouse \
  --query "SELECT count() FROM clickhouse.orders FINAL WHERE cdc_op != 'd'" --password
```

### 3. Build and check the models

```bash
docker compose exec dbt dbt build
```

Here’s the first query I run against the sample data in ClickHouse.

```sql
SELECT
    count() AS payment_attempts,
    countIf(is_successful_payment) AS captured_payments
FROM clickhouse.fct_payments
```

You should get **520,000 attempts** and **405,024 captured payments**. An authorization alone doesn’t count as a capture.

In `fct_orders`, the status comes from the latest payment attempt. The success flag tells you if any attempt was captured. I calculate the net amount after the discount and keep shipping and refunds separate. For example, 200 in items with a 10% discount gives you 180 net. A refund of 45 gives you a refund ratio of 0.25.

## Scheduling and monitoring

Open [Dagster](http://localhost:3001) to check the lineage and enable the hourly schedules after the first build. The schedules use Cairo time.

[Prometheus](http://localhost:9090/targets) scrapes the Kafka exporter. To graph consumer lag in [Grafana](http://localhost:3000), add `http://prometheus:9090` as a Prometheus data source and query `kafka_consumergroup_lag`. The screenshots in `docs/` show my setup. Dashboards aren’t provisioned automatically.
