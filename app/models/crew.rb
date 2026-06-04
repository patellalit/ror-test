# frozen_string_literal: true

class Crew < ApplicationRecord
  has_many :crew_technicians, dependent: :destroy
  has_many :technicians, through: :crew_technicians
  has_many :inventory_parts, dependent: :destroy
  has_many :work_orders, dependent: :destroy
  has_many :restock_lists, dependent: :destroy
end
