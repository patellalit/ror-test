# frozen_string_literal: true

class Client < ApplicationRecord
  has_many :work_orders, dependent: :destroy
end
