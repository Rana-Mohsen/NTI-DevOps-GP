# Deployment Guide

## 1. Prerequisites

- Docker Desktop with Docker Compose support.
- Git.

## 2. Configure Environment Variables

Create your local environment file:

```bash
cp .env.example .env
```

Configure the database connection using your local credentials. Make sure the database hostname is `db` when running through Docker Compose.

The `.env` file contains local configuration and is excluded from Git.

## 3. Run the Full Stack

From the project directory, execute:

```bash
docker compose up -d --build
```

This single command builds and starts the Flask application and PostgreSQL database.

Verify that both services are running:

```bash
docker compose ps
```

The application is available on port `3000`:

```text
http://localhost:3000
```

## 4. Verify Application and Database Health

Check application health:

```bash
curl -i http://localhost:3000/healthz
```

Expected: HTTP 200.

Check database connectivity:

```bash
curl -i http://localhost:3000/db-check
```

Expected: HTTP 200 when PostgreSQL is available.

To verify database failure and recovery:

1. Stop PostgreSQL:

   ```bash
   docker compose stop db
   ```

2. Check `/db-check`. It should return HTTP 500, while `/healthz` should continue returning HTTP 200.

3. Start PostgreSQL again:

   ```bash
   docker compose start db
   ```

4. Wait until the database is healthy, then check `/db-check` again. It should return HTTP 200 without restarting the Flask application.

## 5. Verify Database Persistence

PostgreSQL data is stored in the named Docker volume `postgres_data`, mounted at `/var/lib/postgresql/data`.

To verify persistence:

1. Insert a test record directly into PostgreSQL and retrieve it:

   ```bash
   docker compose exec db psql -U appuser -d appdb
   ```

   ```sql
   CREATE TABLE IF NOT EXISTS persistence_test (
       id SERIAL PRIMARY KEY,
       message TEXT NOT NULL
   );

   INSERT INTO persistence_test (message)
   VALUES ('NTI Docker persistence test');

   SELECT * FROM persistence_test;
   ```

2. Exit PostgreSQL:

   ```sql
   \q
   ```

3. Remove and recreate the containers:

   ```bash
   docker compose down
   docker compose up -d
   ```

4. After PostgreSQL becomes healthy, retrieve the record again:

   ```bash
   docker compose exec db psql -U appuser -d appdb
   ```

   ```sql
   SELECT * FROM persistence_test;
   ```

The original record should still exist because the named volume is preserved when containers are removed.

**Note:** This test verifies PostgreSQL volume persistence using a direct database insert; the current Flask application does not expose a data-writing endpoint.

Do not use `docker compose down -v`, as this removes the named volume and its data.

## 6. Evidence

The following screenshots document the required tests:

### Full stack running

![Stack running](evidence/01-stack-running.png)

### Database persistence

Before container restart:

![Data before restart](evidence/02-data-before-restart.png)

After container restart:

![Data after restart](evidence/03-data-after-restart.png)

### Database failure and recovery

Database stopped:

![Database stopped](evidence/04-db-stopped.png)

Database recovered:

![Database recovered](evidence/05-db-recovered.png)

### Secrets verification

![No secrets committed](evidence/06-no-secrets.png)
