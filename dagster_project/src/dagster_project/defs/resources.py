import os
from pathlib import Path

import dagster as dg
from dagster_dbt import DbtCliResource
from dagster_clickhouse import ClickhouseResource


DBT_PROFILES_DIR = Path(os.getenv("DBT_PROFILES_DIR", "/usr/app/dbt"))
DBT_PROJECT_DIR = DBT_PROFILES_DIR / "fintech_dbt"


@dg.definitions
def resources():
    return dg.Definitions(
        resources={
            "dbt": DbtCliResource(
                project_dir=DBT_PROJECT_DIR,
                profiles_dir=DBT_PROFILES_DIR,
            ),
            "clickhouse": ClickhouseResource(
                host="clickhouse",
                port=9000,
                database="clickhouse",
                user=dg.EnvVar("CLICKHOUSE_USER"),
                password=dg.EnvVar("CLICKHOUSE_PASSWORD"),
            ),
        }
    )