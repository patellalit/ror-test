# frozen_string_literal: true

require "swagger_helper"

RSpec.describe "Api::V1::WorkOrdersSync", type: :request do
  let(:Authorization) { "Bearer #{ENV.fetch('API_TOKEN', 'test-api-token')}" }

  path "/api/v1/work_orders/sync" do
    post "Sync work orders" do
      tags "Work Orders"
      security [ BearerAuth: [] ]
      consumes "application/json"
      produces "application/json"

      parameter name: :payload, in: :body, schema: {
        type: :object,
        properties: {
          crew_id: { type: :integer },
          technician_id: { type: :integer },
          work_orders: {
            type: :array,
            items: {
              type: :object,
              properties: {
                reference_id: { type: :string },
                client_id: { type: :integer },
                date: { type: :string, format: :date },
                consumed_parts: {
                  type: :array,
                  items: {
                    type: :object,
                    properties: {
                      part_id: { type: :integer },
                      quantity: { type: :integer }
                    },
                    required: %w[part_id quantity]
                  }
                }
              },
              required: %w[reference_id client_id date consumed_parts]
            }
          }
        },
        required: %w[crew_id technician_id work_orders]
      }

      response "200", "partial success" do
        include_context "crew with inventory"

        before { inventory_a.update!(current_stock: 4) }

        let(:payload) do
          {
            crew_id: crew.id,
            technician_id: technician.id,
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
          }
        end

        run_test! do |response|
          body = JSON.parse(response.body)
          expect(body["status"]).to eq("partial_success")
        end
      end

      response "401", "unauthorized" do
        let(:Authorization) { "Bearer invalid" }
        let(:payload) { { crew_id: 1, technician_id: 1, work_orders: [] } }

        run_test!
      end
    end
  end
end
