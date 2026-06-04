# Database Design

PostgreSQL 16 schema for the Field Service Management Work Order Sync API. Optimized for row-level locking, idempotent sync, financial accuracy, and restock deduplication.

See also: [ARCHITECTURE.md](../ARCHITECTURE.md) for service-layer flow and [api-design.md](api-design.md) for the sync contract.

---

## Entity Relationship Diagram

```mermaid
erDiagram
  crews ||--o{ crew_technicians : has
  technicians ||--o{ crew_technicians : member_of
  crews ||--o{ inventory_parts : stocks
  parts ||--o{ inventory_parts : catalog
  crews ||--o{ work_orders : owns
  clients ||--o{ work_orders : billed_to
  technicians ||--o{ work_orders : synced_by
  work_orders ||--o{ work_order_lines : consumes
  parts ||--o{ work_order_lines : part
  crews ||--o{ restock_lists : has
  restock_lists ||--o{ restock_list_items : contains
  parts ||--o{ restock_list_items : part
```

---

## Tables

### `crews`

Fleet units that share a vehicle inventory.

| Column     | Type         | Notes                    |
|------------|--------------|--------------------------|
| `id`       | `bigint` PK  |                          |
| `name`     | `string`     | Optional display name    |
| `created_at` | `datetime` |                          |
| `updated_at` | `datetime` |                          |

---

### `technicians`

Mobile users — created **without** a crew. Crew membership is modeled separately (many-to-many).

| Column     | Type         | Notes                    |
|------------|--------------|--------------------------|
| `id`       | `bigint` PK  |                          |
| `name`     | `string`     | Optional                 |
| `email`    | `string`     | Optional, unique if used |
| `created_at` | `datetime` |                          |
| `updated_at` | `datetime` |                          |

---

### `crew_technicians`

Join table linking crews and technicians. A technician may belong to **multiple** crews; sync validates membership for the `crew_id` in the request payload.

| Column          | Type         | Notes                         |
|-----------------|--------------|-------------------------------|
| `id`            | `bigint` PK  |                               |
| `crew_id`       | `bigint` FK  | NOT NULL → `crews.id`         |
| `technician_id` | `bigint` FK  | NOT NULL → `technicians.id`   |
| `created_at`    | `datetime`   |                               |
| `updated_at`    | `datetime`   |                               |

**Constraints**

- `UNIQUE (crew_id, technician_id)` — no duplicate membership row

**Sync validation (application layer)**

```sql
SELECT 1 FROM crew_technicians
WHERE crew_id = :crew_id AND technician_id = :technician_id
```

Return `404` (or `400`) if no row exists — technician is not assigned to that crew for this sync.

---

### `clients`

Customers invoiced after work orders are processed.

| Column     | Type         | Notes                    |
|------------|--------------|--------------------------|
| `id`       | `bigint` PK  |                          |
| `name`     | `string`     | Optional                 |
| `created_at` | `datetime` |                          |
| `updated_at` | `datetime` |                          |

---

### `parts`

Global SKU catalog (shared across crews).

| Column     | Type         | Notes                    |
|------------|--------------|--------------------------|
| `id`       | `bigint` PK  |                          |
| `sku`      | `string`     | Unique, optional         |
| `name`     | `string`     | NOT NULL                 |
| `created_at` | `datetime` |                          |
| `updated_at` | `datetime` |                          |

---

### `inventory_parts`

Crew-scoped stock row. Source of truth for `current_stock` and live `unit_cost_cents`.

| Column              | Type         | Notes                              |
|---------------------|--------------|------------------------------------|
| `id`                | `bigint` PK  |                                    |
| `crew_id`           | `bigint` FK  | NOT NULL → `crews.id`              |
| `part_id`           | `bigint` FK  | NOT NULL → `parts.id`              |
| `current_stock`     | `integer`    | NOT NULL, default 0, `>= 0`      |
| `unit_cost_cents`   | `bigint`     | NOT NULL, e.g. 250 = $2.50         |
| `reorder_threshold` | `integer`    | NOT NULL, default 0                |
| `reorder_quantity`  | `integer`    | NOT NULL, default 0                |
| `created_at`        | `datetime`   |                                    |
| `updated_at`        | `datetime`   |                                    |

**Constraints**

- `UNIQUE (crew_id, part_id)` — one stock row per part per crew
- `CHECK (current_stock >= 0)`
- `CHECK (unit_cost_cents >= 0)`
- `CHECK (reorder_threshold >= 0)`
- `CHECK (reorder_quantity >= 0)`

---

### `work_orders`

Persisted jobs after successful sync. Used for invoicing (COGS total on header).

| Column          | Type         | Notes                                      |
|-----------------|--------------|--------------------------------------------|
| `id`            | `bigint` PK  |                                            |
| `crew_id`       | `bigint` FK  | NOT NULL → `crews.id`                      |
| `technician_id` | `bigint` FK  | NOT NULL → `technicians.id`                |
| `client_id`     | `bigint` FK  | NOT NULL → `clients.id`                    |
| `reference_id`  | `string`     | NOT NULL — mobile offline id               |
| `work_date`     | `date`       | NOT NULL — from payload `date`             |
| `cogs_cents`    | `bigint`     | NOT NULL — sum of line costs at sync time  |
| `sync_status`   | `string`     | NOT NULL, e.g. `processed`                 |
| `created_at`    | `datetime`   |                                            |
| `updated_at`    | `datetime`   |                                            |

**Constraints**

- `UNIQUE (crew_id, reference_id)` — idempotent replay of same offline work order

---

### `work_order_lines`

Line-level audit trail with **cost snapshot** at sync time (COGS immutability if `inventory_parts.unit_cost_cents` changes later).

| Column            | Type         | Notes                          |
|-------------------|--------------|--------------------------------|
| `id`              | `bigint` PK  |                                |
| `work_order_id`   | `bigint` FK  | NOT NULL → `work_orders.id`    |
| `part_id`         | `bigint` FK  | NOT NULL → `parts.id`          |
| `quantity`        | `integer`    | NOT NULL, `> 0`                |
| `unit_cost_cents` | `bigint`     | NOT NULL — copied at deduct    |
| `line_cogs_cents` | `bigint`     | NOT NULL — `quantity * unit_cost_cents` |
| `created_at`      | `datetime`   |                                |
| `updated_at`      | `datetime`   |                                |

**COGS formula (work order header)**

```
cogs_cents = SUM(work_order_lines.line_cogs_cents)
```

---

### `restock_lists`

Procurement shopping lists per crew. Only one **active** (unpurchased) list per crew at a time.

| Column     | Type         | Notes                                    |
|------------|--------------|------------------------------------------|
| `id`       | `bigint` PK  |                                          |
| `crew_id`  | `bigint` FK  | NOT NULL → `crews.id`                    |
| `status`   | `string`     | NOT NULL — `active` or `purchased`       |
| `created_at` | `datetime` |                                          |
| `updated_at` | `datetime` |                                          |

**Constraints**

- Partial unique index: one `active` list per `crew_id` (see Indexes)

---

### `restock_list_items`

Parts queued for reorder on an active list.

| Column           | Type         | Notes                               |
|------------------|--------------|-------------------------------------|
| `id`             | `bigint` PK  |                                     |
| `restock_list_id`| `bigint` FK  | NOT NULL → `restock_lists.id`       |
| `part_id`        | `bigint` FK  | NOT NULL → `parts.id`               |
| `quantity`       | `integer`    | NOT NULL — from `reorder_quantity`  |
| `created_at`     | `datetime`   |                                     |
| `updated_at`     | `datetime`   |                                     |

**Constraints**

- `UNIQUE (restock_list_id, part_id)` — no duplicate part on same list (restock dedupe rule)

---

## Indexes

| Index | Table | Columns | Rationale |
|-------|-------|---------|-----------|
| `idx_inventory_parts_crew_part` | `inventory_parts` | `(crew_id, part_id)` | Lock/deduct hot path; backs unique constraint |
| `idx_crew_technicians_crew_technician` | `crew_technicians` | `(crew_id, technician_id)` UNIQUE | Membership lookup on sync |
| `idx_crew_technicians_technician` | `crew_technicians` | `(technician_id)` | List crews for a technician |
| `idx_work_orders_crew_reference` | `work_orders` | `(crew_id, reference_id)` UNIQUE | Idempotent sync / offline replay |
| `idx_work_orders_client` | `work_orders` | `(client_id)` | Invoicing queries |
| `idx_work_orders_crew_date` | `work_orders` | `(crew_id, work_date)` | Reporting |
| `idx_restock_lists_crew_status` | `restock_lists` | `(crew_id, status)` | Find active list |
| `idx_restock_list_items_list_part` | `restock_list_items` | `(restock_list_id, part_id)` UNIQUE | Dedupe on active list |
| `idx_restock_lists_one_active_per_crew` | `restock_lists` | `(crew_id)` WHERE `status = 'active'` | Enforce one active list per crew (PostgreSQL partial unique) |

---

## Concurrency and Locking

### Problem

Multiple technicians in the same crew may sync batches at the same millisecond. Without locking, two transactions can both read `current_stock = 4`, each deduct 4, and oversell inventory.

### Strategy

1. **Transaction per work order** — not per batch (partial success; see [ARCHITECTURE.md](../ARCHITECTURE.md)).
2. Inside the work-order transaction:
   - Load `inventory_parts` for `crew_id` + all `part_id`s in the work order.
   - `SELECT ... FOR UPDATE` via ActiveRecord `.lock`.
   - **Lock rows in ascending `part_id` order** — consistent lock ordering prevents deadlocks when two syncs touch overlapping SKUs.
3. Validate `current_stock >= requested_quantity` for each line.
4. Decrement with defensive update:
   ```sql
   UPDATE inventory_parts
   SET current_stock = current_stock - :qty
   WHERE id = :id AND current_stock >= :qty;
   ```
   If `rows_affected = 0`, treat as insufficient stock and roll back **only this work order**.
5. `CHECK (current_stock >= 0)` as database safety net.

### Cross-request behavior

Concurrent HTTP requests block on `FOR UPDATE` until the prior work-order transaction commits. Stock cannot go negative if application logic and constraints are applied together.

---

## Restock List Rules

After a successful deduct for a given `inventory_part`:

1. If `current_stock <= reorder_threshold`, evaluate restock.
2. Find or create the crew's `restock_lists` row with `status = 'active'` (within the same work-order transaction).
3. If `restock_list_items` already has this `part_id` on that active list, **skip** (do not add again).
4. Otherwise insert `restock_list_items` with `quantity = reorder_quantity`.

---

## Idempotency

Mobile apps may retry the same batch after a timeout.

| Scenario | Behavior |
|----------|----------|
| `reference_id` already exists for `crew_id` with `sync_status = processed` | Return `reference_id` in `processed[]` without re-deducting |
| Same `reference_id` in one batch twice | Process first; second treated as idempotent success |

Enforced by `UNIQUE (crew_id, reference_id)` on `work_orders`.

---

## Performance Notes

| Practice | Reason |
|----------|--------|
| One query to load all `inventory_parts` for a work order's `part_id`s | Avoid N+1 inside deduct |
| No batch-wide transaction | Failed WO must not roll back successful siblings |
| Composite index on `(crew_id, part_id)` | Fast lock target lookup |
| Snapshot costs on `work_order_lines` | No joins to live inventory for historical COGS |
| Partial unique index for active restock list | Cheap “get or create active list” without table scans |

**Not recommended for this module:** SQLite in test for concurrency specs — use PostgreSQL to exercise real row locks.

---

## Seed Data (planned)

For local development and request specs:

- 1–2 crews, 2–3 technicians (standalone records, no `crew_id` on `technicians`)
- `crew_technicians` rows: technician A on crew 1 only; technician B on crew 1 and crew 2 (multi-crew demo)
- 2 clients, 3 parts with `inventory_parts` per crew (one row intentionally low stock for partial-success demos)
- Optional pre-existing active `restock_list` to test dedupe

Documented in README after Rails implementation.
