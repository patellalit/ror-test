# frozen_string_literal: true

puts "Seeding..."

def seed_crew(name)
  Crew.find_or_create_by!(name: name)
end

def seed_technician(email, name)
  Technician.find_or_create_by!(email: email) { |t| t.name = name }
end

crew = seed_crew("Alpha Crew")
crew_b = seed_crew("Beta Crew")
demo_crew = seed_crew("Demo Partial Success")

tech1 = seed_technician("alex@example.com", "Alex Tech")
tech2 = seed_technician("blake@example.com", "Blake Tech")

CrewTechnician.find_or_create_by!(crew: crew, technician: tech1)
CrewTechnician.find_or_create_by!(crew: crew, technician: tech2)
CrewTechnician.find_or_create_by!(crew: crew_b, technician: tech2)
CrewTechnician.find_or_create_by!(crew: demo_crew, technician: tech1)

client15 = Client.find_or_create_by!(name: "Client 15")
client18 = Client.find_or_create_by!(name: "Client 18")

part10 = Part.find_or_create_by!(sku: "CABLE-A") { |p| p.name = "Cable A" }
part15 = Part.find_or_create_by!(sku: "FILTER-B") { |p| p.name = "Filter B" }

[
  [ crew, 8, 250, 5, 50 ],
  [ demo_crew, 4, 250, 5, 50 ]
].each do |target_crew, stock, cost, threshold, reorder_qty|
  ip = InventoryPart.find_or_initialize_by(crew: target_crew, part: part10)
  ip.assign_attributes(
    current_stock: stock,
    unit_cost_cents: cost,
    reorder_threshold: threshold,
    reorder_quantity: reorder_qty
  )
  ip.save!
end

ip15 = InventoryPart.find_or_initialize_by(crew: crew, part: part15)
ip15.assign_attributes(current_stock: 100, unit_cost_cents: 100, reorder_threshold: 10, reorder_quantity: 25)
ip15.save!

puts "Seed complete."
puts "  Alpha Crew id=#{crew.id}, technician id=#{tech1.id} (#{tech1.email})"
puts "  Demo Partial Success crew id=#{demo_crew.id} (part #{part10.id} stock=4 for partial_success demo)"
puts "  Clients: #{client15.id} (#{client15.name}), #{client18.id} (#{client18.name})"
puts "  Parts: #{part10.id} (Cable A), #{part15.id} (Filter B)"
puts ""
puts "Sample curl (Alpha Crew, after fresh seed):"
puts <<~CURL
  curl -X POST http://localhost:3737/api/v1/work_orders/sync \\
    -H "Content-Type: application/json" \\
    -H "Authorization: Bearer dev-api-token" \\
    -d '{
      "crew_id": #{crew.id},
      "technician_id": #{tech1.id},
      "work_orders": [
        {
          "reference_id": "wo_1001",
          "client_id": #{client15.id},
          "date": "2026-06-02",
          "consumed_parts": [
            { "part_id": #{part10.id}, "quantity": 4 },
            { "part_id": #{part15.id}, "quantity": 24 }
          ]
        },
        {
          "reference_id": "wo_1002",
          "client_id": #{client18.id},
          "date": "2026-06-02",
          "consumed_parts": [
            { "part_id": #{part10.id}, "quantity": 4 }
          ]
        }
      ]
    }'
CURL
