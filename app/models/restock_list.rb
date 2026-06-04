# frozen_string_literal: true

class RestockList < ApplicationRecord
  STATUSES = %w[active purchased].freeze

  belongs_to :crew
  has_many :restock_list_items, dependent: :destroy

  validates :status, inclusion: { in: STATUSES }
end
