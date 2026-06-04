# frozen_string_literal: true

require "rails_helper"

RSpec.describe InventoryPart, type: :model do
  it "rejects negative current_stock" do
    record = build(:inventory_part, current_stock: -1)

    expect(record).not_to be_valid
    expect(record.errors[:current_stock]).to be_present
  end

  it "enforces one inventory row per crew and part" do
    existing = create(:inventory_part)
    duplicate = build(:inventory_part, crew: existing.crew, part: existing.part)

    expect(duplicate).not_to be_valid
  end
end
