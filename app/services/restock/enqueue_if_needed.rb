# frozen_string_literal: true

module Restock
  class EnqueueIfNeeded
    def self.call(crew_id:, inventory_rows:)
      new(crew_id: crew_id, inventory_rows: inventory_rows).call
    end

    def initialize(crew_id:, inventory_rows:)
      @crew_id = crew_id
      @inventory_rows = inventory_rows
    end

    def call
      @inventory_rows.each do |row|
        next if row.current_stock > row.reorder_threshold
        next if row.reorder_quantity <= 0

        list = active_list
        next if RestockListItem.exists?(restock_list_id: list.id, part_id: row.part_id)

        RestockListItem.create!(
          restock_list: list,
          part_id: row.part_id,
          quantity: row.reorder_quantity
        )
      end
    end

    private

    def active_list
      RestockList.find_or_create_by!(crew_id: @crew_id, status: "active")
    end
  end
end
