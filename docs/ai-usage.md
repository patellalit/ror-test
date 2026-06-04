# AI-Assisted Development Disclosure

This document describes how AI tools were used on the Field Service Management Work Order Sync API, what was reviewed manually, and where engineering judgment stayed with the author. It satisfies the assignment requirement to document AI usage while demonstrating ownership of the design and implementation.

---

## Approach

AI was treated as a **pair programmer and technical writer**, not an autonomous author. I used it to accelerate exploration (architecture options, schema sketches, test matrices) and boilerplate (Rails scaffolding, repetitive specs), then **read, ran, and corrected** every path that touches money, inventory, or concurrency.

Decisions I would not delegate without review:

- Transaction boundaries (batch vs work-order scope)
- Pessimistic locking order and oversell prevention
- Idempotency semantics for offline `reference_id`
- API error contracts and HTTP status choices
- Docker networking (`sharednet` + external Postgres)

---

## Tools Used

| Tool | Model / context | Role in this project |
|------|-----------------|----------------------|
| **Cursor (Agent)** | Composer-class agent | End-to-end implementation, Docker/RSpec wiring, doc set, iterative fixes from test failures |
| **Cursor (Plan mode)** | Same workspace | Documentation-only architecture plan (SOLID, DB, API, testing) before code |
| **Cursor (Ask / chat)** | — | Clarification of concurrency (`FOR UPDATE`, deadlock ordering, partial success) |

No code was committed without running the suite in Docker against PostgreSQL on `sharednet`.

---

## Prompts That Shaped the Solution

Paraphrased for brevity; full thread history lives in the Cursor workspace.

### 1. Architecture and documentation (docs-first)

**Intent:** Produce assignment-grade architecture without jumping to code—DRY/SOLID, performance-minded PostgreSQL, RSpec strategy, protected Swagger.

**Outcome:** `ARCHITECTURE.md`, `docs/database-design.md`, `docs/api-design.md`, `docs/testing-strategy.md`, and `README.md` structure. I adjusted the crew–technician model to **many-to-many** (`crew_technicians`) after re-reading operational reality (technicians on multiple crews).

### 2. Database and concurrency

**Intent:** Schema with row-level locking, COGS snapshots on lines, restock dedupe, idempotent `(crew_id, reference_id)`.

**Outcome:** Single migration, partial unique index for one active restock list per crew, `CHECK (current_stock >= 0)`. I validated the locking narrative in a dedicated review (sorted `part_id`, conditional `UPDATE`, per-WO transactions).

### 3. Implementation

**Intent:** Rails 7.2 API-only app—batch sync, service objects, thin controller, Bearer auth, rswag.

**Outcome:** `Inventory::DeductParts`, `WorkOrders::BatchSyncService` / `ProcessWorkOrderService`, `Restock::EnqueueIfNeeded`. Docker Compose on **`sharednet`** without an embedded DB service (matches my local Postgres container).

**Human edits:** Compose port **3737**, seed output with copy-paste curl, optional spec expansion (`success` / `failure` / validation paths), `.env.example` tracked in git.

### 4. Testing

**Intent:** RSpec coverage aligned to evaluation criteria—partial batch, concurrency, COGS, restock, membership.

**Outcome:** 26 examples including integration spec with `use_transactional_tests = false` for real row locks. I fixed factory uniqueness and request-spec hash syntax issues found only at runtime.

### 5. Requirements gap review

**Intent:** Compare `new-requirements.md` to implementation before submission.

**Outcome:** Confirmed core rules covered; added optional specs and README curl alignment with seed IDs.

---

## What I Reviewed Manually (Human Review)

| Area | Review action |
|------|----------------|
| **Partial success** | Confirmed failed WO does not roll back siblings; verified via service + request specs |
| **Concurrency** | Threaded integration spec on PostgreSQL; traced `lock` + `ORDER BY part_id` in `DeductParts` |
| **COGS** | Ensured header total matches snapshotted line costs; multi-part example (4×250 + 24×100) |
| **Restock** | Threshold `<=`, no duplicate `(restock_list_id, part_id)` on active list |
| **Idempotency** | Replay of processed `reference_id` does not double-deduct |
| **Security** | `API_TOKEN` via `secure_compare`; Swagger behind HTTP Basic on `/api-docs` |
| **Ops** | `DATABASE_URL` from `.env`; `db:create` / `migrate` / `seed` on shared Postgres |

### Checklist (can explain in interview)

- [x] Per-work-order transactions — batch orchestration stays outside a single DB transaction
- [x] `FOR UPDATE` + ascending `part_id` — avoids lost updates and deadlocks
- [x] COGS snapshots on `work_order_lines` — invoice history stable if unit cost changes
- [x] Restock dedupe — DB unique constraint + `exists?` before insert
- [x] Idempotent sync — `UNIQUE (crew_id, reference_id)` + early return in `ProcessWorkOrderService`
- [x] Protected API docs — middleware + env credentials, not public OpenAPI
- [x] All submitted code — read and executed locally in Docker

---

## What AI Did Not Decide

- Using **external Postgres** on `sharednet` instead of a compose `db` service
- Returning **200 OK** with `partial_success` (mobile-friendly retries) vs 422 for business failures
- **404** for validation/membership errors (documented in `api-design.md`; could be 400 in a v2 API)
- Keeping **integer cents** (`bigint`) rather than `money` gem or decimals

---

## Ownership Statement

I designed and understand this submission. AI generated drafts and scaffolding; I directed scope, corrected the data model (crew–technician membership), ran tests, and fixed production-adjacent issues (Docker networking, port mapping, seed/curl consistency). I can walk through any file in `app/services/` and the migration without referring back to the agent.

**Author:** Lalit  
**Date:** 2026-06-04  
**Repository:** https://github.com/patellalit/ror-test

---

## Time Spent (approximate)

| Activity | Hours |
|----------|-------|
| Requirements + architecture / docs | 1.5 |
| Rails app, migrations, services, API | 2.5 |
| Docker, sharednet, seeds, manual curl | 0.5 |
| RSpec + concurrency / edge-case specs | 1.0 |
| README, ai-usage, submission polish | 0.5 |
| **Total** | **~6** |

Matches [README.md](../README.md). Adjust line items if your tracked time differs.
