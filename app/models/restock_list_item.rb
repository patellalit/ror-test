# frozen_string_literal: true

class RestockListItem < ApplicationRecord
  belongs_to :restock_list
  belongs_to :part

  validates :quantity, numericality: { greater_than: 0, only_integer: true }
  validates :part_id, uniqueness: { scope: :restock_list_id }
end
