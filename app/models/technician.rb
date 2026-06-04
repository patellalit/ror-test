# frozen_string_literal: true

class Technician < ApplicationRecord
  has_many :crew_technicians, dependent: :destroy
  has_many :crews, through: :crew_technicians
  has_many :work_orders, dependent: :destroy

  validates :email, uniqueness: true, allow_nil: true
end
