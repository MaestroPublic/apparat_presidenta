"""Wait for the migration database without disclosing the connection string."""

import os
import time

import psycopg


if __name__ == "__main__":
    connection_string = os.environ["PA_MIGRATION_DATABASE_URL"]
    for attempt in range(30):
        try:
            with psycopg.connect(connection_string, connect_timeout=3) as connection:
                connection.execute("SELECT 1")
            break
        except psycopg.OperationalError:
            if attempt == 29:
                raise SystemExit("The migration database did not become reachable.") from None
            time.sleep(3)
