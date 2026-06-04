# frozen_string_literal: true

FactoryBot.define do
  factory :inventory_part do
    crew
    part
    current_stock { 100 }
    unit_cost_cents { 250 }
    reorder_threshold { 10 }
    reorder_quantity { 50 }

    trait :low_stock do
      current_stock { 2 }
    end
  end
end
