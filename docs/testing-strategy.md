# Testing Strategy

RSpec test plan for the Work Order Sync API. Tests prove business rules, concurrency safety, and API contract (including rswag-generated Swagger).

See also: [ARCHITECTURE.md](../ARCHITECTURE.md) | [api-design.md](api-design.md) | [database-design.md](database-design.md)

---

## Test Pyramid

```mermaid
flowchart TB
  subgraph integration [Integration few]
    Concurrency[Concurrent sync spec]
  end
  subgraph request [Request layer]
    RequestSpec[POST work_orders sync]
    RswagSpec[rswag OpenAPI spec]
  end
  subgraph services [Service layer many]
    BatchSpec[BatchSyncService]
    ProcessSpec[ProcessWorkOrderService]
    InventorySpec[Inventory deduct lock]
    RestockSpec[Restock enqueue]
    CostingSpec[CalculateCogs]
  end
  subgraph models [Model layer]
    ModelSpec[validations associations]
  end
  models --> services
  services --> request
  request --> integration
```

| Layer | Tool | Speed | Purpose |
|-------|------|-------|---------|
| Models | RSpec + FactoryBot | Fast | Validations, uniqueness, money fields |
| Services | RSpec | Fast | Business rules in isolation |
| Requests | `rspec-rails` request specs | Medium | Full HTTP cycle |
| Integration | RSpec + threads/`parallel` | Slower | Real PostgreSQL locking |
| Contract | rswag | Medium | OpenAPI + same examples as API |

---

## Tools

| Gem / tool | Role |
|------------|------|
| `rspec-rails` | Core framework |
| `factory_bot_rails` | Test data |
| `shoulda-matchers` | Optional — association/validation matchers |
| `rswag` | Request specs → `swagger/v1/swagger.yaml` |
| PostgreSQL test DB | **Required** for lock/concurrency specs |

**Do not use SQLite** for concurrency integration tests — row locking behavior differs from production PostgreSQL.

---

## Directory Layout (planned)

```
spec/
  factories/
    crews.rb
    technicians.rb
    crew_technicians.rb
    clients.rb
    parts.rb
    inventory_parts.rb
    work_orders.rb
  models/
    crew_technician_spec.rb
    inventory_part_spec.rb
    work_order_spec.rb
    restock_list_item_spec.rb
  services/
    work_orders/
      batch_sync_service_spec.rb
      process_work_order_service_spec.rb
    inventory/
      deduct_parts_spec.rb
    restock/
      add_to_active_list_spec.rb
    costing/
      calculate_cogs_spec.rb
  requests/
    api/v1/
      work_orders_sync_spec.rb
  integration/
    concurrent_sync_spec.rb
  swagger/
    v1/
      work_orders_sync_spec.rb
  rails_helper.rb
  spec_helper.rb
```

---

## Must-Cover Scenarios

### 1. Partial batch success (core requirement)

| Given | When | Then |
|-------|------|------|
| WO1 parts in stock, WO2 requests more than available | `BatchSyncService` runs batch | WO1 persisted; WO2 in `failed[]`; response `partial_success` |
| WO1 committed | DB query | `work_orders` exists for `wo_1001`; inventory deducted |
| WO2 failed | DB query | No `work_order` for `wo_1002`; WO1 stock not rolled back |

**Spec:** `spec/services/work_orders/batch_sync_service_spec.rb`

---

### 2. Concurrent syncs (race condition)

| Given | When | Then |
|-------|------|------|
| `current_stock = 4` for part 10 | Two threads POST sync each deducting 4 | Exactly one succeeds; other gets `Insufficient stock for part_id: 10` |
| After both complete | `inventory_parts.current_stock` | `0`, never negative |

**Spec:** `spec/integration/concurrent_sync_spec.rb`  
**Requires:** PostgreSQL, not transactional fixtures wrapping entire example (use truncation or `use_transactional_tests = false` for this file).

---

### 3. COGS calculation

| Given | When | Then |
|-------|------|------|
| Part 10: `unit_cost_cents = 250`, qty 4; Part 15: 100, qty 24 | Process work order | `cogs_cents = 1000 + 2400 = 3400` |
| Later inventory cost changes | Read `work_order_lines` | Snapshot `unit_cost_cents` unchanged |

**Spec:** `spec/services/costing/calculate_cogs_spec.rb`, `spec/services/work_orders/process_work_order_service_spec.rb`

---

### 4. Restock lists

| Given | When | Then |
|-------|------|------|
| `reorder_threshold = 5`, stock goes to 5 after deduct | Process WO | Item added to active restock list with `reorder_quantity` |
| Part already on active list | Second WO crosses threshold again | No duplicate `restock_list_items` row |
| No active list for crew | First threshold breach | Creates `restock_lists` with `status = active` |

**Spec:** `spec/services/restock/add_to_active_list_spec.rb`

---

### 5. Idempotency

| Given | When | Then |
|-------|------|------|
| `wo_1001` already `processed` for crew | Sync same `reference_id` again | In `processed[]`; stock not deducted twice |
| Unique constraint | DB | `UNIQUE (crew_id, reference_id)` enforced |

**Spec:** `spec/services/work_orders/process_work_order_service_spec.rb`

---

### 6. Crew–technician membership

| Given | When | Then |
|-------|------|------|
| Technician exists but no `crew_technicians` row for crew 1 | Sync with `crew_id: 1` | `404` — not a member of crew |
| Technician on crew 1 and crew 2 | Sync with `crew_id: 2` | Allowed; deducts crew 2 inventory only |

**Spec:** `spec/models/crew_technician_spec.rb`, `spec/requests/api/v1/work_orders_sync_spec.rb`

---

### 7. Validations and API errors

| Case | Expected HTTP |
|------|---------------|
| Missing `Authorization` | `401` |
| `technician_id` not in `crew_technicians` for `crew_id` | `404` or `400` (document in api-design) |
| `quantity: 0` | `400` |
| Unknown `part_id` for crew | `404` |
| Malformed JSON | `400` |

**Spec:** `spec/requests/api/v1/work_orders_sync_spec.rb`

---

## Factory Guidelines (DRY)

```ruby
# Example traits — planned
FactoryBot.define do
  factory :crew
  factory :technician
  factory :crew_technician
  factory :inventory_part do
    current_stock { 100 }
    unit_cost_cents { 250 }
    reorder_threshold { 10 }
    reorder_quantity { 50 }
  end
  trait :low_stock do
    current_stock { 2 }
  end
end
```

Shared context:

```ruby
# spec/support/crew_inventory_context.rb — planned
RSpec.shared_context "crew with inventory" do
  let(:crew) { create(:crew) }
  let(:technician) { create(:technician) }
  before { create(:crew_technician, crew: crew, technician: technician) }
  # ...
end
```

---

## rswag / Swagger Specs

Request specs double as API documentation:

```ruby
# Pseudocode — spec/swagger/v1/work_orders_sync_spec.rb
path "/api/v1/work_orders/sync" do
  post "Sync work orders" do
    security [BearerAuth: []]
    # ...
    response "200", "partial success" do
      # run_batch_with_low_stock_on_part_10
    end
  end
end
```

Generate OpenAPI:

```bash
bundle exec rake rswag:specs:swaggerize
```

Commit output: `swagger/v1/swagger.yaml`

---

## Running Tests (planned — fill in README after implementation)

```bash
# Setup test database
bundle exec rails db:test:prepare

# Full suite
bundle exec rspec

# Single file
bundle exec rspec spec/services/work_orders/batch_sync_service_spec.rb

# With documentation
bundle exec rspec --format documentation
```

---

## Coverage Priorities

| Priority | Area | Reason |
|----------|------|--------|
| P0 | Partial success + concurrency | Assignment evaluation focus |
| P0 | COGS snapshots | Financial correctness |
| P1 | Restock dedupe | Business rule easy to miss |
| P1 | Idempotency | Offline mobile retries |
| P2 | Request validation edge cases | Professional readiness |
| P2 | rswag contract | Submission documentation |

---

## CI Recommendations (planned)

- Run `bundle exec rspec` on PostgreSQL service container
- Fail build if `swagger/v1/swagger.yaml` out of date vs rswag (optional `git diff` check)
- Do not skip integration specs in CI

---

## What We Do Not Test (YAGNI)

- Purchased restock list workflow (out of scope)
- Performance load tests (document as future work)
- Every permutation of invalid JSON keys — focus on contract boundaries
