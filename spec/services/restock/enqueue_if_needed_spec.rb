# frozen_string_literal: true

require "rails_helper"

RSpec.describe Restock::EnqueueIfNeeded do
  include_context "crew with inventory"

  it "adds part to active restock list when at threshold" do
    inventory_a.update!(current_stock: 5, reorder_threshold: 5, reorder_quantity: 50)

    described_class.call(crew_id: crew.id, inventory_rows: [ inventory_a ])

    list = RestockList.find_by!(crew: crew, status: "active")
    item = RestockListItem.find_by!(restock_list: list, part: part_a)
    expect(item.quantity).to eq(50)
  end

  it "does not duplicate part on active restock list" do
    inventory_a.update!(current_stock: 5, reorder_threshold: 5, reorder_quantity: 50)
    list = RestockList.create!(crew: crew, status: "active")
    RestockListItem.create!(restock_list: list, part: part_a, quantity: 50)

    expect {
      described_class.call(crew_id: crew.id, inventory_rows: [ inventory_a ])
    }.not_to change(RestockListItem, :count)
  end
end
