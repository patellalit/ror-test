# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::WorkOrdersSync", type: :request do
  let(:auth_headers) do
    {
      "Content-Type" => "application/json",
      "Authorization" => "Bearer test-api-token"
    }
  end

  def post_sync(payload, headers: auth_headers)
    post "/api/v1/work_orders/sync", params: payload.to_json, headers: headers
  end

  describe "with valid crew inventory" do
    include_context "crew with inventory"

    let!(:inventory_b) do
      create(:inventory_part, crew: crew, part: part_b, current_stock: 100, unit_cost_cents: 100)
    end

    def sync_payload(overrides = {})
      {
        crew_id: crew.id,
        technician_id: technician.id,
        work_orders: [
          {
            reference_id: "wo_1001",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 2 } ]
          }
        ]
      }.deep_merge(overrides)
    end

    it "returns success when all work orders process" do
      post_sync sync_payload(
        work_orders: [
          {
            reference_id: "wo_ok_1",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 1 } ]
          },
          {
            reference_id: "wo_ok_2",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_b.id, quantity: 1 } ]
          }
        ]
      )

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["status"]).to eq("success")
      expect(body["processed"]).to contain_exactly("wo_ok_1", "wo_ok_2")
      expect(body["failed"]).to eq([])
    end

    it "returns failure when every work order fails" do
      inventory_a.update!(current_stock: 1)

      post_sync sync_payload(
        work_orders: [
          {
            reference_id: "wo_fail_1",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 5 } ]
          },
          {
            reference_id: "wo_fail_2",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 5 } ]
          }
        ]
      )

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["status"]).to eq("failure")
      expect(body["processed"]).to eq([])
      expect(body["failed"].size).to eq(2)
    end

    it "returns partial_success with exact insufficient stock error message" do
      inventory_a.update!(current_stock: 4)

      post_sync sync_payload(
        work_orders: [
          {
            reference_id: "wo_1001",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 4 } ]
          },
          {
            reference_id: "wo_1002",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 4 } ]
          }
        ]
      )

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["status"]).to eq("partial_success")
      expect(body["processed"]).to eq([ "wo_1001" ])
      expect(body["failed"].first["reference_id"]).to eq("wo_1002")
      expect(body["failed"].first["error"]).to eq("Insufficient stock for part_id: #{part_a.id}")
    end

    it "persists multi-part COGS for a successful work order" do
      post_sync sync_payload(
        work_orders: [
          {
            reference_id: "wo_multi",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [
              { part_id: part_a.id, quantity: 4 },
              { part_id: part_b.id, quantity: 24 }
            ]
          }
        ]
      )

      expect(response).to have_http_status(:ok)
      order = WorkOrder.find_by!(reference_id: "wo_multi")
      expect(order.cogs_cents).to eq((4 * 250) + (24 * 100))
      expect(order.work_order_lines.count).to eq(2)
    end

    it "returns error when technician is not a crew member" do
      outsider = create(:technician)

      post_sync sync_payload(technician_id: outsider.id)

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["error"]).to include("not a member")
    end

    it "returns error for unknown part in crew inventory" do
      other_part = create(:part)

      post_sync sync_payload(
        work_orders: [
          {
            reference_id: "wo_bad_part",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: other_part.id, quantity: 1 } ]
          }
        ]
      )

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["error"]).to include("not in crew inventory")
    end
  end

  describe "authentication" do
    it "returns unauthorized without token" do
      post_sync({ crew_id: 1, technician_id: 1, work_orders: [] },
                headers: { "Content-Type" => "application/json" })

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "request validation" do
    include_context "crew with inventory"

    it "returns error for empty work_orders array" do
      post_sync({ crew_id: crew.id, technician_id: technician.id, work_orders: [] })

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["error"]).to include("non-empty array")
    end

    it "returns error for zero quantity" do
      post_sync({
        crew_id: crew.id,
        technician_id: technician.id,
        work_orders: [
          {
            reference_id: "wo_zero",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 0 } ]
          }
        ]
      })

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["error"]).to include("greater than 0")
    end

    it "returns error for unknown crew_id" do
      post_sync({
        crew_id: 999_999,
        technician_id: technician.id,
        work_orders: [
          {
            reference_id: "wo_1",
            client_id: client.id,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 1 } ]
          }
        ]
      })

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["error"]).to include("Crew not found")
    end

    it "returns error for unknown client_id" do
      post_sync({
        crew_id: crew.id,
        technician_id: technician.id,
        work_orders: [
          {
            reference_id: "wo_1",
            client_id: 999_999,
            date: "2026-06-02",
            consumed_parts: [ { part_id: part_a.id, quantity: 1 } ]
          }
        ]
      })

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["error"]).to include("Client not found")
    end
  end
end
