# frozen_string_literal: true

class WorkOrder < ApplicationRecord
  SYNC_STATUSES = %w[processed].freeze

  belongs_to :crew
  belongs_to :technician
  belongs_to :client
  has_many :work_order_lines, dependent: :destroy

  validates :reference_id, presence: true, uniqueness: { scope: :crew_id }
  validates :work_date, presence: true
  validates :cogs_cents, numericality: { greater_than_or_equal_to: 0, only_integer: true }
  validates :sync_status, inclusion: { in: SYNC_STATUSES }
end
