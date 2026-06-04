# frozen_string_literal: true

require "rails_helper"

RSpec.describe Costing::CalculateCogs do
  it "sums line cogs cents" do
    snapshots = [
      Inventory::DeductParts::LineSnapshot.new(part_id: 1, quantity: 4, unit_cost_cents: 250, line_cogs_cents: 1000),
      Inventory::DeductParts::LineSnapshot.new(part_id: 2, quantity: 24, unit_cost_cents: 100, line_cogs_cents: 2400)
    ]

    expect(described_class.call(snapshots)).to eq(3400)
  end
end
