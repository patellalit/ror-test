# Field Service Management — Work Order Sync API

## Overview

You are building a core module for a Field Service Management application used by mobile technicians (e.g., HVAC repair, cable installation, or plumbing). Technicians work in "Crews" and share a digital inventory of consumable parts (cables, screws, filters) kept in a shared fleet vehicle.

Because these technicians often work in remote areas without cellular service, the mobile app works offline. When they return to a Wi-Fi zone, the app syncs all of their completed "Work Orders" to the cloud simultaneously in large batches.

## The Task

Create a Ruby on Rails API endpoint (and the underlying domain logic) that receives a batch of WorkOrder logs from a technician, safely deducts the consumed parts from the shared Crew Inventory, and automatically generates procurement shopping lists when stock runs low.

## The Input Payload

The endpoint will receive a JSON payload containing an array of completed work orders:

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

## Business Rules & Constraints

### Shared Inventory & Concurrency (The Core Challenge)

- A Crew shares many InventoryParts.
- Multiple technicians in the same crew might have their apps reconnect to the internet and sync their work orders at the exact same millisecond.
- You must ensure that concurrent syncs do not cause a race condition that oversells the inventory. Stock cannot drop below 0.

### Job Costing (COGS)

- Every InventoryPart has a current `unit_cost_cents` (e.g., 250 = $2.50).
- When a WorkOrder is processed successfully, the system must calculate the total Cost of Goods Sold (COGS) for that specific job based on the parts used, and save the order to the database so the client can be invoiced later.

### Automated Restock Lists

- Each InventoryPart has a `reorder_threshold` and a `reorder_quantity`.
- If a job deducts stock and causes the `current_stock` to fall at or below the `reorder_threshold`, the system must automatically add the `reorder_quantity` of that part to the crew's active RestockList.
- **Constraint:** If the part is already on an active (unpurchased) restock list, do not add it again.

### Fault Tolerance (Partial Success)

- If a specific WorkOrder requests more inventory than is currently available, that specific order should be rejected (marked as a failed sync in the response payload).
- **Crucial:** A failure of one work order must not roll back the entire batch. The other valid orders in the JSON payload must still be processed and saved successfully.

## Expected Output

The API should return a JSON response summarizing the sync result:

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

## Creative Freedom & Technical Approach

- **AI-Assisted Development:** We encourage you to use AI tools (such as GitHub Copilot, ChatGPT, or similar) during development, leveraging AI effectively is an important part of our daily workflow. However, please ensure you fully understand and can explain any code generated with AI, as your submission reflects your professional judgment and technical ownership.
- **Architecture Decisions:** The implementation approach, API, and data storage structure are entirely up to you. Show us your decision-making process and attention to detail.
- **Beyond Minimums:** This is your opportunity to demonstrate expertise beyond the core requirements. It's perfectly acceptable if you don't implement every feature you envision. In such a case, document your thought process and outline what additional improvements you would make. This demonstrates your planning abilities and shows how you would make the solution more robust in a real-world scenario.

## Evaluation Criteria

We'll assess your submission based on:

- **Technical Excellence:** Code quality, architecture decisions (e.g., separation of concerns, keeping controllers thin), and adherence to best practices.
- **Problem Solving:** Your approach to technical challenges, specifically database locking mechanics (preventing race conditions) and transaction boundaries (handling partial success).
- **Modern Practices:** Use of contemporary Ruby on Rails patterns, efficient ActiveRecord querying (N+1 prevention), and proper data modeling (e.g., handling financial fields).
- **Attention to Detail:** Data persistence integrity, comprehensive validations, and defensive programming against edge cases.
- **Professional Readiness:** Clear documentation, robust testing (RSpec), and clean, consistent coding style.

## How to Submit

- Reply to the email with the Git project repository link; do not forget to grant access if it is private.
- Ensure your repository includes all necessary files. Do not push commits after submission.
- Include a clean `README.md` with instructions on:
  - How to start the app, run the RSpec test suite, and trigger a sample API request (e.g., a cURL command).
  - Solution walk-through
  - Approximate time spent (e.g., "Time spent: ~8 hours")
  - AI tools and prompts used
