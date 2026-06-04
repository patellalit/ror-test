# frozen_string_literal: true

module WorkOrders
  class SyncRequestValidator
    class ValidationError < StandardError; end

    def self.call(params)
      new(params).call
    end

    def initialize(params)
      @params = params
    end

    def call
      validate_presence!
      validate_work_orders_array!
      validate_crew!
      validate_technician_membership!
      validate_clients_and_parts!
      build_work_order_dtos
    end

    private

    def validate_presence!
      raise ValidationError, "crew_id is required" if @params[:crew_id].blank?
      raise ValidationError, "technician_id is required" if @params[:technician_id].blank?
      raise ValidationError, "work_orders is required" if @params[:work_orders].nil?
    end

    def validate_work_orders_array!
      raise ValidationError, "work_orders must be a non-empty array" unless @params[:work_orders].is_a?(Array) && @params[:work_orders].any?

      @params[:work_orders].each do |wo|
        raise ValidationError, "reference_id is required" if wo[:reference_id].blank?
        raise ValidationError, "client_id is required" if wo[:client_id].blank?
        raise ValidationError, "date is required" if wo[:date].blank?
        validate_consumed_parts!(wo[:consumed_parts])
      end
    end

    def validate_consumed_parts!(parts)
      raise ValidationError, "consumed_parts must be a non-empty array" unless parts.is_a?(Array) && parts.any?

      parts.each do |part|
        raise ValidationError, "part_id is required" if part[:part_id].blank?
        raise ValidationError, "quantity must be greater than 0" unless part[:quantity].to_i.positive?
      end
    end

    def crew
      @crew ||= Crew.find_by(id: @params[:crew_id]) || raise(ValidationError, "Crew not found")
    end

    def validate_crew!
      crew
    end

    def technician
      @technician ||= Technician.find_by(id: @params[:technician_id]) || raise(ValidationError, "Technician not found")
    end

    def validate_technician_membership!
      technician
      return if CrewTechnician.exists?(crew_id: crew.id, technician_id: technician.id)

      raise ValidationError, "Technician #{technician.id} is not a member of crew #{crew.id}"
    end

    def validate_clients_and_parts!
      client_ids = @params[:work_orders].map { |wo| wo[:client_id].to_i }.uniq
      missing_clients = client_ids - Client.where(id: client_ids).pluck(:id)
      raise ValidationError, "Client not found: #{missing_clients.first}" if missing_clients.any?

      part_ids = @params[:work_orders].flat_map { |wo| wo[:consumed_parts].map { |p| p[:part_id].to_i } }.uniq
      crew_part_ids = InventoryPart.where(crew_id: crew.id, part_id: part_ids).pluck(:part_id)
      missing_parts = part_ids - crew_part_ids
      raise ValidationError, "Part not in crew inventory: #{missing_parts.first}" if missing_parts.any?
    end

    def build_work_order_dtos
      {
        crew: crew,
        technician: technician,
        work_orders: @params[:work_orders].map do |wo|
          WorkOrderDto.new(
            reference_id: wo[:reference_id].to_s,
            client_id: wo[:client_id].to_i,
            work_date: Date.parse(wo[:date].to_s),
            consumed_parts: wo[:consumed_parts].map do |p|
              { part_id: p[:part_id].to_i, quantity: p[:quantity].to_i }
            end
          )
        end
      }
    end
  end
end
