# frozen_string_literal: true

FactoryBot.define do
  factory :part do
    sequence(:name) { |n| "Part #{n}" }
    sequence(:sku) { |n| "SKU-#{n}-#{SecureRandom.hex(4)}" }
  end
end
