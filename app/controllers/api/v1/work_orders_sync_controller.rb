# frozen_string_literal: true

module Api
  module V1
    class WorkOrdersSyncController < ApplicationController
      include ApiAuthentication

      def create
        validated = WorkOrders::SyncRequestValidator.call(sync_params)
        result = WorkOrders::BatchSyncService.call(**validated)

        render json: serialize_result(result), status: :ok
      rescue WorkOrders::SyncRequestValidator::ValidationError => e
        render json: { error: e.message }, status: :not_found
      end

      private

      def sync_params
        params.permit(
          :crew_id,
          :technician_id,
          work_orders: [
            :reference_id,
            :client_id,
            :date,
            { consumed_parts: %i[part_id quantity] }
          ]
        ).to_h.deep_symbolize_keys
      end

      def serialize_result(result)
        {
          status: result.status,
          processed: result.processed,
          failed: result.failed
        }
      end
    end
  end
end
