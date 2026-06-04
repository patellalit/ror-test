# frozen_string_literal: true

require "rails_helper"

RSpec.describe WorkOrders::BatchSyncService do
  include_context "crew with inventory"

  let(:work_order_ok) do
    WorkOrders::WorkOrderDto.new(
      reference_id: "wo_1001",
      client_id: client.id,
      work_date: Date.new(2026, 6, 2),
      consumed_parts: [ { part_id: part_a.id, quantity: 2 } ]
    )
  end

  let(:work_order_fail) do
    WorkOrders::WorkOrderDto.new(
      reference_id: "wo_1002",
      client_id: client.id,
      work_date: Date.new(2026, 6, 2),
      consumed_parts: [ { part_id: part_a.id, quantity: 500 } ]
    )
  end

  it "returns partial_success when one work order fails" do
    inventory_a.update!(current_stock: 4)

    result = described_class.call(
      crew: crew,
      technician: technician,
      work_orders: [ work_order_ok, work_order_fail ]
    )

    expect(result.status).to eq("partial_success")
    expect(result.processed).to eq([ "wo_1001" ])
    expect(result.failed.first[:reference_id]).to eq("wo_1002")
    expect(result.failed.first[:error]).to include("part_id: #{part_a.id}")

    expect(WorkOrder.find_by(reference_id: "wo_1001")).to be_present
    expect(WorkOrder.find_by(reference_id: "wo_1002")).to be_nil
    expect(inventory_a.reload.current_stock).to eq(2)
  end

  it "returns success when all work orders process" do
    result = described_class.call(
      crew: crew,
      technician: technician,
      work_orders: [ work_order_ok ]
    )

    expect(result.status).to eq("success")
    expect(result.processed).to eq([ "wo_1001" ])
    expect(result.failed).to eq([])
  end

  it "returns failure when no work orders process" do
    inventory_a.update!(current_stock: 1)
    failing = WorkOrders::WorkOrderDto.new(
      reference_id: "wo_fail_only",
      client_id: client.id,
      work_date: Date.new(2026, 6, 2),
      consumed_parts: [ { part_id: part_a.id, quantity: 10 } ]
    )

    result = described_class.call(
      crew: crew,
      technician: technician,
      work_orders: [ failing ]
    )

    expect(result.status).to eq("failure")
    expect(result.processed).to eq([])
    expect(result.failed.size).to eq(1)
  end
end
