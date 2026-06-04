# frozen_string_literal: true

require "rails_helper"

RSpec.describe WorkOrders::ProcessWorkOrderService do
  include_context "crew with inventory"

  let(:work_order_dto) do
    WorkOrders::WorkOrderDto.new(
      reference_id: "wo_idem",
      client_id: client.id,
      work_date: Date.new(2026, 6, 2),
      consumed_parts: [ { part_id: part_a.id, quantity: 1 } ]
    )
  end

  it "persists COGS from snapshotted line costs" do
    inventory_a.update!(unit_cost_cents: 250)

    described_class.call(crew: crew, technician: technician, work_order: work_order_dto)

    order = WorkOrder.find_by!(reference_id: "wo_idem")
    expect(order.cogs_cents).to eq(250)
    line = order.work_order_lines.first
    expect(line.unit_cost_cents).to eq(250)
  end

  it "returns success without double deduct on idempotent replay" do
    described_class.call(crew: crew, technician: technician, work_order: work_order_dto)
    stock_after_first = inventory_a.reload.current_stock

    result = described_class.call(crew: crew, technician: technician, work_order: work_order_dto)

    expect(result.success).to be(true)
    expect(inventory_a.reload.current_stock).to eq(stock_after_first)
  end
end
