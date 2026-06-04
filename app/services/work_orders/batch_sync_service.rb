# frozen_string_literal: true

module WorkOrders
  class BatchSyncService
    SyncResult = Data.define(:status, :processed, :failed)

    def self.call(crew:, technician:, work_orders:)
      new(crew: crew, technician: technician, work_orders: work_orders).call
    end

    def initialize(crew:, technician:, work_orders:)
      @crew = crew
      @technician = technician
      @work_orders = work_orders
    end

    def call
      processed = []
      failed = []

      @work_orders.each do |work_order|
        result = ProcessWorkOrderService.call(
          crew: @crew,
          technician: @technician,
          work_order: work_order
        )

        if result.success
          processed << result.reference_id
        else
          failed << { reference_id: result.reference_id, error: result.error }
        end
      end

      SyncResult.new(
        status: derive_status(processed, failed),
        processed: processed,
        failed: failed
      )
    end

    private

    def derive_status(processed, failed)
      if failed.empty?
        "success"
      elsif processed.empty?
        "failure"
      else
        "partial_success"
      end
    end
  end
end
