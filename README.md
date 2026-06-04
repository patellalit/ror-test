# Field Service Management — Work Order Sync API

Ruby on Rails 7.2 API for offline-first mobile technicians: batch sync of completed work orders, safe crew inventory deduction under concurrency, COGS recording for invoicing, and automated restock lists.

**Repository:** [github.com/patellalit/ror-test](https://github.com/patellalit/ror-test)  
**Specification:** [new-requirements.md](new-requirements.md)

## Documentation


| Document                                             | Description                                     |
| ---------------------------------------------------- | ----------------------------------------------- |
| [ARCHITECTURE.md](ARCHITECTURE.md)                   | SOLID layers, services, transaction boundaries  |
| [docs/database-design.md](docs/database-design.md)   | Schema, locking, crew–technician membership     |
| [docs/api-design.md](docs/api-design.md)             | Endpoint contract, Swagger protection           |
| [docs/testing-strategy.md](docs/testing-strategy.md) | RSpec coverage plan                             |
| [docs/ai-usage.md](docs/ai-usage.md)                 | AI disclosure, review checklist, time breakdown |


## Prerequisites

- Docker Desktop
- Git
- PostgreSQL reachable on Docker network `**sharednet`** (separate container; hostname `postgres` in `.env`)
- Or: Ruby 3.3+, PostgreSQL 16, Bundler

## Get the code

**https://github.com/patellalit/ror-test**

HTTPS:

```bash
git clone https://github.com/patellalit/ror-test.git
cd ror-test
```

SSH:

```bash
git clone git@github.com:patellalit/ror-test.git
cd ror-test
```

If the repository is private, grant reviewers access before submission.

## Quick start (Docker)

Requires PostgreSQL on the external Docker network `**sharednet**` (hostname `postgres` in `.env`).

```bash
# From repo root after clone (see "Get the code" above)
cp .env.example .env
# Edit .env if your postgres host, user, password, or DB name differ

docker compose build web
docker compose up -d web
docker compose exec web bin/rails db:create db:migrate db:seed
```

API: `http://localhost:3737`  
Swagger UI: `http://localhost:3737/api-docs`

### Swagger UI (two different auth layers)


| Step                       | What                                            | Credentials                                                                     |
| -------------------------- | ----------------------------------------------- | ------------------------------------------------------------------------------- |
| Open `/api-docs`           | HTTP Basic (browser prompt)                     | `SWAGGER_USER` / `SWAGGER_PASSWORD` from `.env` (default `swagger` / `swagger`) |
| **Authorize** (green lock) | Bearer token for **Try it out** on the sync API | `API_TOKEN` from `.env` (default `dev-api-token`) — **not** any random string   |


Swagger UI does not validate the Bearer token; it only stores what you enter and sends it on **Try it out**. The Rails API rejects wrong or missing tokens with `401`.

If the UI shows **“No operations defined in spec!”**, regenerate and commit `swagger/v1/swagger.yaml` (see below), then hard-refresh the page.

## Setup (local Ruby)

```bash
git clone https://github.com/patellalit/ror-test.git
cd ror-test

bundle install
cp .env.example .env
# Point DATABASE_URL at your PostgreSQL instance (host/port/user/password)
bin/rails db:prepare db:seed
bin/rails server
```

App runs at `http://localhost:3000` unless you set `PORT=3737`.

## Run tests

```bash
docker compose --profile test run --rm test
```

Regenerate OpenAPI (from request specs; requires `rswag-specs` / test group):

```bash
docker compose exec web bash -c "RAILS_ENV=test bundle exec rake rswag:specs:swaggerize"
# or locally: RAILS_ENV=test bundle exec rake rswag:specs:swaggerize
```

## Sample API request

After seeding, Rails prints IDs and a **ready-to-run curl** (IDs match your database).

```bash
export API_TOKEN=dev-api-token

docker compose exec web bin/rails db:seed
# Copy the "Sample curl" block from the output, or use the template below on a fresh DB.
```

**Fresh database IDs** (first `db:seed` on empty DB): crew `1`, technician `1`, clients `1` / `2`, parts `1` (Cable A) / `2` (Filter B).

```bash
curl -X POST http://localhost:3737/api/v1/work_orders/sync \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_TOKEN}" \
  -d '{
    "crew_id": 1,
    "technician_id": 1,
    "work_orders": [
      {
        "reference_id": "wo_1001",
        "client_id": 1,
        "date": "2026-06-02",
        "consumed_parts": [
          { "part_id": 1, "quantity": 4 },
          { "part_id": 2, "quantity": 24 }
        ]
      },
      {
        "reference_id": "wo_1002",
        "client_id": 2,
        "date": "2026-06-02",
        "consumed_parts": [
          { "part_id": 1, "quantity": 4 }
        ]
      }
    ]
  }'
```

Expected on Alpha Crew with 8 units of part 1: `partial_success` — `wo_1001` processed, `wo_1002` failed with `Insufficient stock for part_id: 1`.

**Partial_success demo (guaranteed):** use **Demo Partial Success** crew (seed prints its `crew_id`; only 4 units of part 1). Same curl but set `crew_id` to that value and use `client_id` / `part_id` from seed output.

## Solution walkthrough

1. `POST /api/v1/work_orders/sync` validates Bearer token, crew membership (`crew_technicians`), clients, and parts.
2. `WorkOrders::BatchSyncService` processes each work order in its **own transaction**.
3. `Inventory::DeductParts` locks `inventory_parts` with `SELECT FOR UPDATE` (sorted `part_id`), validates stock, deducts with a conditional `UPDATE`.
4. COGS is stored on `work_orders` and snapshotted on `work_order_lines`.
5. `Restock::EnqueueIfNeeded` adds parts to the crew's active restock list when stock crosses `reorder_threshold` (no duplicate lines).
6. Response: `status`, `processed[]`, `failed[]` — failures do not roll back sibling work orders in the batch.

Details: [ARCHITECTURE.md](ARCHITECTURE.md), [docs/database-design.md](docs/database-design.md#concurrency-and-locking).

## Environment variables


| Variable                            | Purpose                        |
| ----------------------------------- | ------------------------------ |
| `DATABASE_URL`                      | PostgreSQL connection          |
| `API_TOKEN`                         | Bearer token for sync endpoint |
| `SWAGGER_USER` / `SWAGGER_PASSWORD` | HTTP Basic for `/api-docs`     |


## Time spent

**Time spent: 6 hours**

## AI tools

See [docs/ai-usage.md](docs/ai-usage.md).