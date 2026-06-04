# frozen_string_literal: true

class CrewTechnician < ApplicationRecord
  belongs_to :crew
  belongs_to :technician

  validates :crew_id, uniqueness: { scope: :technician_id }
end
