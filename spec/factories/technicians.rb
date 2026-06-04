# frozen_string_literal: true

FactoryBot.define do
  factory :technician do
    sequence(:name) { |n| "Technician #{n}" }
    sequence(:email) { |n| "tech#{n}-#{SecureRandom.hex(4)}@example.com" }
  end
end
