# frozen_string_literal: true

FactoryBot.define do
  factory :crew do
    sequence(:name) { |n| "Crew #{n}" }
  end
end
