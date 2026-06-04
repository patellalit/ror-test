# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrewTechnician, type: :model do
  it "enforces unique crew and technician pair" do
    membership = create(:crew_technician)
    duplicate = build(:crew_technician, crew: membership.crew, technician: membership.technician)

    expect(duplicate).not_to be_valid
  end
end
