# frozen_string_literal: true

class Part < ApplicationRecord
  has_many :inventory_parts, dependent: :destroy
  has_many :work_order_lines, dependent: :destroy
  has_many :restock_list_items, dependent: :destroy

  validates :name, presence: true
  validates :sku, uniqueness: true, allow_nil: true
end
