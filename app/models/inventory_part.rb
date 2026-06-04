# frozen_string_literal: true

class InventoryPart < ApplicationRecord
  belongs_to :crew
  belongs_to :part

  validates :current_stock, numericality: { greater_than_or_equal_to: 0, only_integer: true }
  validates :unit_cost_cents, numericality: { greater_than_or_equal_to: 0, only_integer: true }
  validates :reorder_threshold, numericality: { greater_than_or_equal_to: 0, only_integer: true }
  validates :reorder_quantity, numericality: { greater_than_or_equal_to: 0, only_integer: true }
  validates :part_id, uniqueness: { scope: :crew_id }
end
