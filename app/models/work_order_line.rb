# frozen_string_literal: true

class WorkOrderLine < ApplicationRecord
  belongs_to :work_order
  belongs_to :part

  validates :quantity, numericality: { greater_than: 0, only_integer: true }
  validates :unit_cost_cents, numericality: { greater_than_or_equal_to: 0, only_integer: true }
  validates :line_cogs_cents, numericality: { greater_than_or_equal_to: 0, only_integer: true }
end
