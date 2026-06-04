# frozen_string_literal: true

FactoryBot.define do
  factory :work_order do
    crew
    technician
    client
    sequence(:reference_id) { |n| "wo_#{n}" }
    work_date { Date.new(2026, 6, 2) }
    cogs_cents { 0 }
    sync_status { "processed" }
  end
end
