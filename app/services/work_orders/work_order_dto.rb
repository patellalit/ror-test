# frozen_string_literal: true

module WorkOrders
  WorkOrderDto = Data.define(
    :reference_id,
    :client_id,
    :work_date,
    :consumed_parts
  )
end
