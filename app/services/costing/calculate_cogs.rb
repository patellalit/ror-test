# frozen_string_literal: true

module Costing
  class CalculateCogs
    def self.call(line_snapshots)
      line_snapshots.sum(&:line_cogs_cents)
    end
  end
end
