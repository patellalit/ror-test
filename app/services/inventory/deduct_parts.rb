# frozen_string_literal: true

module Inventory
  # Locks crew inventory rows, validates stock, and deducts with a conditional UPDATE.
  class DeductParts
    LineSnapshot = Data.define(:part_id, :quantity, :unit_cost_cents, :line_cogs_cents)

    def self.call(crew_id:, consumed_parts:)
      new(crew_id: crew_id, consumed_parts: consumed_parts).call
    end

    def initialize(crew_id:, consumed_parts:)
      @crew_id = crew_id
      @quantities_by_part_id = consumed_parts.each_with_object({}) do |part, hash|
        part_id = part[:part_id].to_i
        hash[part_id] = part[:quantity].to_i
      end
    end

    def call
      part_ids = @quantities_by_part_id.keys.sort
      rows = load_locked_rows(part_ids)
      ensure_all_parts_present!(part_ids, rows)
      validate_availability!(rows)
      deduct!(rows)
      build_snapshots(rows)
    end

    private

    def load_locked_rows(part_ids)
      InventoryPart
        .where(crew_id: @crew_id, part_id: part_ids)
        .order(:part_id)
        .lock
        .to_a
    end

    def ensure_all_parts_present!(part_ids, rows)
      found = rows.map(&:part_id)
      missing = part_ids - found
      raise InsufficientStockError, missing.first if missing.any?
    end

    def validate_availability!(rows)
      rows.each do |row|
        requested = @quantities_by_part_id[row.part_id]
        raise InsufficientStockError, row.part_id if row.current_stock < requested
      end
    end

    def deduct!(rows)
      rows.each do |row|
        requested = @quantities_by_part_id[row.part_id]
        updated = InventoryPart.where(id: row.id).where("current_stock >= ?", requested)
                               .update_all([ "current_stock = current_stock - ?", requested ])
        raise InsufficientStockError, row.part_id if updated.zero?

        row.current_stock -= requested
      end
    end

    def build_snapshots(rows)
      rows.map do |row|
        qty = @quantities_by_part_id[row.part_id]
        unit_cost = row.unit_cost_cents
        LineSnapshot.new(
          part_id: row.part_id,
          quantity: qty,
          unit_cost_cents: unit_cost,
          line_cogs_cents: qty * unit_cost
        )
      end
    end
  end
end
