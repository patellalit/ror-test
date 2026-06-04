# frozen_string_literal: true

module WorkOrders
  class ProcessWorkOrderService
    Result = Data.define(:success, :reference_id, :error)

    def self.call(crew:, technician:, work_order:)
      new(crew: crew, technician: technician, work_order: work_order).call
    end

    def initialize(crew:, technician:, work_order:)
      @crew = crew
      @technician = technician
      @work_order = work_order
    end

    def call
      existing = WorkOrder.find_by(crew_id: @crew.id, reference_id: @work_order.reference_id)
      return success_result if existing&.sync_status == "processed"

      WorkOrder.transaction do
        line_snapshots = Inventory::DeductParts.call(
          crew_id: @crew.id,
          consumed_parts: @work_order.consumed_parts
        )

        inventory_rows = InventoryPart.where(crew_id: @crew.id, part_id: line_snapshots.map(&:part_id)).to_a
        cogs_cents = Costing::CalculateCogs.call(line_snapshots)

        order = WorkOrder.create!(
          crew: @crew,
          technician: @technician,
          client_id: @work_order.client_id,
          reference_id: @work_order.reference_id,
          work_date: @work_order.work_date,
          cogs_cents: cogs_cents,
          sync_status: "processed"
        )

        line_snapshots.each do |snapshot|
          WorkOrderLine.create!(
            work_order: order,
            part_id: snapshot.part_id,
            quantity: snapshot.quantity,
            unit_cost_cents: snapshot.unit_cost_cents,
            line_cogs_cents: snapshot.line_cogs_cents
          )
        end

        Restock::EnqueueIfNeeded.call(crew_id: @crew.id, inventory_rows: inventory_rows)
      end

      success_result
    rescue Inventory::InsufficientStockError => e
      failure_result(e.message)
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => e
      failure_result(e.message)
    end

    private

    def success_result
      Result.new(success: true, reference_id: @work_order.reference_id, error: nil)
    end

    def failure_result(message)
      Result.new(success: false, reference_id: @work_order.reference_id, error: message)
    end
  end
end
