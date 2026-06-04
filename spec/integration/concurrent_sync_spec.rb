# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Concurrent work order sync", type: :model do
  include_context "crew with inventory"

  self.use_transactional_tests = false

  after do
    RestockListItem.delete_all
    RestockList.delete_all
    WorkOrderLine.delete_all
    WorkOrder.delete_all
    InventoryPart.delete_all
    CrewTechnician.delete_all
    Crew.delete_all
    Technician.delete_all
    Client.delete_all
    Part.delete_all
  end

  before do
    inventory_a.update!(current_stock: 4)
  end

  it "does not oversell inventory when two syncs run concurrently" do
    dto = lambda do |ref|
      WorkOrders::WorkOrderDto.new(
        reference_id: ref,
        client_id: client.id,
        work_date: Date.new(2026, 6, 2),
        consumed_parts: [ { part_id: part_a.id, quantity: 4 } ]
      )
    end

    barrier = Queue.new
    results = Queue.new

    threads = 2.times.map do |i|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          barrier.pop
          result = WorkOrders::BatchSyncService.call(
            crew: crew,
            technician: technician,
            work_orders: [ dto.call("wo_thread_#{i}") ]
          )
          results << result
        end
      end
    end

    2.times { barrier << true }
    threads.each(&:join)

    sync_results = 2.times.map { results.pop }
    successes = sync_results.count { |r| r.processed.any? }
    failures = sync_results.count { |r| r.failed.any? }

    expect(successes).to eq(1)
    expect(failures).to eq(1)
    expect(inventory_a.reload.current_stock).to eq(0)
  end
end
