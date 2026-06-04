# frozen_string_literal: true

module Inventory
  class InsufficientStockError < StandardError
    attr_reader :part_id

    def initialize(part_id)
      @part_id = part_id
      super("Insufficient stock for part_id: #{part_id}")
    end
  end
end
