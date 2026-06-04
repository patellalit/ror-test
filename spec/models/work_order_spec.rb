# frozen_string_literal: true

require "rails_helper"

RSpec.describe WorkOrder, type: :model do
  it "enforces unique reference_id per crew" do
    order = create(:work_order)
    duplicate = build(:work_order, crew: order.crew, reference_id: order.reference_id)

    expect(duplicate).not_to be_valid
  end
end
