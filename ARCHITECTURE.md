# Architecture

System design for the Field Service Management Work Order Sync API — a Rails API-only module that accepts offline work-order batches, deducts crew inventory safely under concurrency, records COGS, and maintains automated restock lists.

**Related docs:** [database-design.md](docs/database-design.md) | [api-design.md](docs/api-design.md) | [testing-strategy.md](docs/testing-strategy.md)

---

## System Context

```mermaid
flowchart LR
  subgraph clients
    Mobile[MobileApp offline first]
  end
  subgraph api [Rails API]
    Controller[Api V1 Controller]
    BatchSync[BatchSyncService]
    ProcessWO[ProcessWorkOrderService]
    Inventory[Inventory domain]
    Restock[Restock domain]
    Costing[Costing]
  end
  subgraph data
    PG[(PostgreSQL)]
  end
  Mobile -->|POST batch sync| Controller
  Controller --> BatchSync
  BatchSync --> ProcessWO
  ProcessWO --> Inventory
  ProcessWO --> Restock
  ProcessWO --> Costing
  Inventory --> PG
  Restock --> PG
  Costing --> PG
```

| In scope | Out of scope (document only) |
|----------|------------------------------|
| Batch sync endpoint | Full technician authentication / OAuth |
| Crew inventory deduct + locking | Invoicing UI and payment |
| COGS persistence | Purchasing / closing restock lists |
| Active restock list automation | Global parts admin UI |

---

## Tech Stack (planned)

| Layer | Choice |
|-------|--------|
| Framework | Ruby on Rails 7.2+ API-only |
| Database | PostgreSQL 16 |
| Testing | RSpec, FactoryBot, rswag |
| API docs | rswag (OpenAPI 3), protected UI |
| Money | Integer cents (`bigint`) — no floats |

---

## Layered Design

Controllers stay thin. Business logic lives in service objects and small domain modules. ActiveRecord models hold validations, associations, and scopes — not orchestration.

```mermaid
sequenceDiagram
  participant C as WorkOrdersSyncController
  participant B as BatchSyncService
  participant P as ProcessWorkOrderService
  participant I as Inventory LockAndDeduct
  participant R as Restock EnqueueIfNeeded
  participant CO as Costing CalculateCogs

  C->>B: call crew_id technician_id work_orders
  loop each work_order independent transaction
    B->>P: call single work order
    P->>P: idempotency check reference_id
    P->>I: lock rows FOR UPDATE sorted part_id
    alt sufficient stock
      I->>I: deduct stock
      P->>CO: snapshot line costs
      P->>P: persist work_order and lines
      I->>R: evaluate reorder thresholds
      P-->>B: processed reference_id
    else insufficient stock
      P-->>B: failed reference_id and error
    end
  end
  B-->>C: SyncResult
```

### Transaction boundaries

| Scope | Transaction? |
|-------|----------------|
| Entire JSON batch | **No** — one failure must not roll back siblings |
| Single work order | **Yes** — deduct, COGS, restock, persist atomically |
| Idempotent replay | Short read + return processed without deduct |

---

## SOLID Mapping

| Principle | How it applies | Planned class / module |
|-----------|----------------|-------------------------|
| **S** — Single Responsibility | Each class does one job | `BatchSyncService` orchestrates only; `Inventory::DeductParts` deducts only; `Restock::EnqueueIfNeeded` handles lists only |
| **O** — Open/Closed | Extend behavior without changing callers | New processors (e.g. audit logging) plug into `ProcessWorkOrderService` via collaborators |
| **L** — Liskov Substitution | All operations return the same result contract | `Result::Success` / `Result::Failure` with `success?` and `error` |
| **I** — Interface Segregation | Small, focused entry points | `Inventory::LockAndLoad` vs `Inventory::ValidateAvailability` — not one mega-interface |
| **D** — Dependency Inversion | Services depend on abstractions in tests | Inject `inventory_gateway` (AR adapter) in service specs |

---

## DRY Rules

| Concern | Single source |
|---------|---------------|
| Stock validation + deduct | `Inventory::DeductParts` only |
| COGS math | `Costing::CalculateCogs` (pure function) |
| API response shape | `WorkOrders::SyncResultBuilder` + serializer |
| OpenAPI examples | rswag request specs — same examples as integration tests |
| Error message format | `Insufficient stock for part_id: N` constant or i18n key |

---

## Service Responsibilities

| Class | Responsibility |
|-------|----------------|
| `WorkOrders::BatchSyncService` | Iterate `work_orders[]`, aggregate `SyncResult`, no shared transaction |
| `WorkOrders::ProcessWorkOrderService` | One work-order transaction boundary |
| `WorkOrders::SyncResultBuilder` | Build `status`, `processed`, `failed` JSON structure |
| `Inventory::LockAndLoadParts` | `FOR UPDATE`, order by `part_id` ASC |
| `Inventory::ValidateAvailability` | Pre-deduct checks |
| `Inventory::DeductParts` | Decrement `current_stock`, defensive UPDATE |
| `Costing::CalculateCogs` | `SUM(quantity * unit_cost_cents)` from snapshots |
| `Restock::EvaluateThresholds` | Compare `current_stock` to `reorder_threshold` |
| `Restock::AddToActiveList` | Find/create active list; dedupe `restock_list_items` |

### Controller (target ~10 lines)

```ruby
# Pseudocode — not implemented yet
result = WorkOrders::BatchSyncService.call(sync_params)
render json: WorkOrderSyncSerializer.new(result), status: :ok
```

---

## Key Design Decisions

| Decision | Rationale |
|----------|-----------|
| Per-work-order transactions | Satisfies partial success requirement |
| `SELECT FOR UPDATE` on `inventory_parts` | Prevents overselling under concurrent syncs |
| Lock `part_id` ascending | Deadlock avoidance |
| `UNIQUE (crew_id, reference_id)` | Offline idempotency |
| Cost snapshot on `work_order_lines` | Invoice COGS stable if unit cost changes later |
| One active `restock_list` per crew | Clear procurement queue; partial unique index |
| `200 OK` for `partial_success` | Mobile-friendly retry semantics |

---

## Planned Application Structure

```
app/
  controllers/
    api/v1/
      work_orders_sync_controller.rb
  models/
    crew.rb
    technician.rb
    crew_technician.rb
    client.rb
    part.rb
    inventory_part.rb
    work_order.rb
    work_order_line.rb
    restock_list.rb
    restock_list_item.rb
  services/
    work_orders/
      batch_sync_service.rb
      process_work_order_service.rb
      sync_result_builder.rb
    inventory/
      lock_and_load_parts.rb
      validate_availability.rb
      deduct_parts.rb
    costing/
      calculate_cogs.rb
    restock/
      evaluate_thresholds.rb
      add_to_active_list.rb
  serializers/
    work_order_sync_serializer.rb
  results/
    sync_result.rb
    work_order_result.rb

spec/
  models/
  services/
  requests/api/v1/
  integration/
  swagger/v1/

swagger/v1/swagger.yaml   # generated by rswag
```

---

## Cross-Cutting Concerns

### Authentication (planned)

- API key or Bearer token on sync endpoint (`Authorization` header)
- Separate credentials for Swagger UI (see [api-design.md](docs/api-design.md))

### Error handling

- Domain failures (insufficient stock) → work order in `failed[]`, not exception for whole request
- Invalid payload (unknown crew, bad JSON) → `400` before processing batch
- `technician_id` must exist in `crew_technicians` for payload `crew_id` (multi-crew technicians) → `404` before processing batch

### Future improvements (beyond minimum)

- Dead-letter queue for repeatedly failing `reference_id`s
- Optimistic locking version column on `inventory_parts` as alternative to pessimistic locks
- Event sourcing for inventory audit trail
- Rate limiting per `crew_id` on sync endpoint

---

## Business Rule Traceability

| Requirement | Where handled |
|-------------|---------------|
| Concurrent sync, stock ≥ 0 | `Inventory::LockAndLoadParts`, DB constraints — [database-design.md](docs/database-design.md) |
| COGS per job | `Costing::CalculateCogs`, `work_order_lines` snapshots |
| Restock when below threshold | `Restock::EvaluateThresholds`, `Restock::AddToActiveList` |
| No duplicate on active restock list | `UNIQUE (restock_list_id, part_id)` + service check |
| Partial batch success | `BatchSyncService` — independent transactions per WO |
