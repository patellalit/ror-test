# API Design

HTTP contract for the Work Order Sync endpoint, validation rules, status codes, and protected Swagger documentation.

See also: [ARCHITECTURE.md](../ARCHITECTURE.md) | [database-design.md](database-design.md) | [new-requirements.md](../new-requirements.md)

---

## Base URL

```
http://localhost:3737/api/v1
```

Production base URL TBD per deployment.

---

## Authentication

| Surface | Method | Notes |
|---------|--------|-------|
| Sync API | Bearer token | Header: `Authorization: Bearer <API_TOKEN>` — env `API_TOKEN` |
| Swagger UI | HTTP Basic | Env `SWAGGER_USER` / `SWAGGER_PASSWORD` |
| Swagger YAML | Same as UI | `/api-docs/v1/swagger.yaml` — not public without credentials |

Unauthorized requests return `401` with JSON body:

```json
{
  "error": "Unauthorized"
}
```

---

## Endpoints

| Method | Path | Description |
|--------|------|-------------|
| `POST` | `/work_orders/sync` | Batch sync completed work orders |
| `GET` | `/api-docs` | Swagger UI (protected) |
| `GET` | `/api-docs/v1/swagger.yaml` | OpenAPI spec (protected) |

---

## POST /work_orders/sync

Accepts a batch of completed work orders from a technician, deducts inventory, records COGS, and triggers restock list updates.

### Request headers

```
Content-Type: application/json
Authorization: Bearer <API_TOKEN>
```

### Request body

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `crew_id` | integer | yes | Crew sharing the vehicle inventory |
| `technician_id` | integer | yes | Must be linked to `crew_id` via `crew_technicians` (technician may belong to multiple crews) |
| `work_orders` | array | yes | May be empty (returns validation error) |
| `work_orders[].reference_id` | string | yes | Offline unique id per crew |
| `work_orders[].client_id` | integer | yes | Must exist |
| `work_orders[].date` | string (ISO date) | yes | Job date, e.g. `2026-06-02` |
| `work_orders[].consumed_parts` | array | yes | At least one part per order |
| `work_orders[].consumed_parts[].part_id` | integer | yes | Must exist in crew inventory |
| `work_orders[].consumed_parts[].quantity` | integer | yes | Must be `> 0` |

### Example request

```json
{
  "crew_id": 1,
  "technician_id": 42,
  "work_orders": [
    {
      "reference_id": "wo_1001",
      "client_id": 15,
      "date": "2026-06-02",
      "consumed_parts": [
        { "part_id": 10, "quantity": 4 },
        { "part_id": 15, "quantity": 24 }
      ]
    },
    {
      "reference_id": "wo_1002",
      "client_id": 18,
      "date": "2026-06-02",
      "consumed_parts": [
        { "part_id": 10, "quantity": 4 }
      ]
    }
  ]
}
```

### Response body

| Field | Type | Description |
|-------|------|-------------|
| `status` | string | `success`, `partial_success`, or `failure` |
| `processed` | string[] | `reference_id`s saved successfully |
| `failed` | object[] | Failed work orders |
| `failed[].reference_id` | string | Offline reference |
| `failed[].error` | string | Human-readable reason |

### Status field semantics

| `status` | Condition |
|----------|-----------|
| `success` | All work orders in batch processed |
| `partial_success` | At least one processed and at least one failed |
| `failure` | Zero processed, one or more failed (optional: all invalid) |

### Example — partial success

HTTP `200 OK`

```json
{
  "status": "partial_success",
  "processed": ["wo_1001"],
  "failed": [
    {
      "reference_id": "wo_1002",
      "error": "Insufficient stock for part_id: 10"
    }
  ]
}
```

### Example — full success

HTTP `200 OK`

```json
{
  "status": "success",
  "processed": ["wo_1001", "wo_1002"],
  "failed": []
}
```

### Example — total failure (batch had only failing orders)

HTTP `200 OK` (recommended for mobile retry) or `422` — document chosen behavior in README after implementation.

```json
{
  "status": "failure",
  "processed": [],
  "failed": [
    {
      "reference_id": "wo_1002",
      "error": "Insufficient stock for part_id: 10"
    }
  ]
}
```

---

## HTTP Status Codes

| Code | When |
|------|------|
| `200` | Sync completed (including `partial_success`) |
| `400` | Malformed JSON, missing required fields, `quantity <= 0`, empty `work_orders` |
| `401` | Missing or invalid `Authorization` |
| `404` | Unknown `crew_id`, `technician_id` not a member of `crew_id` (no `crew_technicians` row), unknown `client_id` or `part_id` for crew |
| `422` | Optional — entire batch rejected before processing (team choice) |
| `500` | Unexpected server error |

### Validation errors (`400` / `404`)

```json
{
  "error": "Technician 42 is not a member of crew 1"
}
```

---

## Processing Rules (API layer)

1. Validate payload shape and associations **before** starting batch processing.
2. Process `work_orders` **sequentially** in request order (order within batch is deterministic).
3. Each work order runs in its **own database transaction**.
4. Failure of work order N does not undo work orders `1..N-1` in the same request.
5. Idempotent `reference_id` for crew → include in `processed` without double deduct.

---

## Sample cURL

```bash
curl -X POST http://localhost:3737/api/v1/work_orders/sync \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_TOKEN}" \
  -d '{
    "crew_id": 1,
    "technician_id": 42,
    "work_orders": [
      {
        "reference_id": "wo_1001",
        "client_id": 15,
        "date": "2026-06-02",
        "consumed_parts": [
          { "part_id": 10, "quantity": 4 },
          { "part_id": 15, "quantity": 24 }
        ]
      },
      {
        "reference_id": "wo_1002",
        "client_id": 18,
        "date": "2026-06-02",
        "consumed_parts": [
          { "part_id": 10, "quantity": 4 }
        ]
      }
    ]
  }'
```

---

## Swagger / OpenAPI (protected)

### Gems (planned)

- `rswag-api` — serve spec
- `rswag-ui` — Swagger UI at `/api-docs`
- `rswag-specs` — generate `swagger/v1/swagger.yaml` from request specs

### Protection

Wrap Swagger routes with Rack middleware or route constraint:

```ruby
# Pseudocode
Rack::Auth::Basic.new(app) do |user, password|
  ActiveSupport::SecurityUtils.secure_compare(user, ENV["SWAGGER_USER"]) &
    ActiveSupport::SecurityUtils.secure_compare(password, ENV["SWAGGER_PASSWORD"])
end
```

### Environment variables

| Variable | Purpose |
|----------|---------|
| `API_TOKEN` | Sync endpoint Bearer token |
| `SWAGGER_USER` | Basic auth username for docs |
| `SWAGGER_PASSWORD` | Basic auth password for docs |

### OpenAPI security schemes (planned)

```yaml
components:
  securitySchemes:
    BearerAuth:
      type: http
      scheme: bearer
    BasicAuth:
      type: http
      scheme: basic
```

- Sync endpoint documents `BearerAuth`
- Swagger UI access documents `BasicAuth` in README (not in public OpenAPI for mobile clients)

### Production guidance

- Do not expose `/api-docs` without authentication
- Prefer disabling Swagger UI in production, or IP allowlist + Basic auth
- Commit generated `swagger/v1/swagger.yaml` for reviewers
- Regenerate via `bundle exec rake rswag:specs:swaggerize`

### Documented operations (planned rswag)

| Operation | Spec file |
|-----------|-----------|
| `POST /api/v1/work_orders/sync` | `spec/swagger/v1/work_orders_sync_spec.rb` |

Examples in spec: `success`, `partial_success`, `401`, `400`.

---

## Versioning

- URL prefix `/api/v1/` for all public endpoints
- Breaking changes → `/api/v2/` with deprecation notice in README
