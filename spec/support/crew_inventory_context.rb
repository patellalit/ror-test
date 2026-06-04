# frozen_string_literal: true

RSpec.shared_context "crew with inventory" do
  let(:crew) { create(:crew) }
  let(:technician) { create(:technician) }
  let!(:membership) { create(:crew_technician, crew: crew, technician: technician) }
  let(:client) { create(:client) }
  let(:part_a) { create(:part) }
  let(:part_b) { create(:part) }
  let!(:inventory_a) do
    create(:inventory_part, crew: crew, part: part_a, current_stock: 100, unit_cost_cents: 250)
  end
  let!(:inventory_b) do
    create(:inventory_part, crew: crew, part: part_b, current_stock: 100, unit_cost_cents: 100)
  end
end
