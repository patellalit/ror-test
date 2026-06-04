# frozen_string_literal: true

class CreateCoreSchema < ActiveRecord::Migration[7.2]
  def change
    create_table :crews do |t|
      t.string :name
      t.timestamps
    end

    create_table :technicians do |t|
      t.string :name
      t.string :email
      t.timestamps
    end
    add_index :technicians, :email, unique: true, where: "email IS NOT NULL"

    create_table :crew_technicians do |t|
      t.references :crew, null: false, foreign_key: true
      t.references :technician, null: false, foreign_key: true
      t.timestamps
    end
    add_index :crew_technicians, %i[crew_id technician_id], unique: true

    create_table :clients do |t|
      t.string :name
      t.timestamps
    end

    create_table :parts do |t|
      t.string :sku
      t.string :name, null: false
      t.timestamps
    end
    add_index :parts, :sku, unique: true, where: "sku IS NOT NULL"

    create_table :inventory_parts do |t|
      t.references :crew, null: false, foreign_key: true
      t.references :part, null: false, foreign_key: true
      t.integer :current_stock, null: false, default: 0
      t.bigint :unit_cost_cents, null: false, default: 0
      t.integer :reorder_threshold, null: false, default: 0
      t.integer :reorder_quantity, null: false, default: 0
      t.timestamps
    end
    add_index :inventory_parts, %i[crew_id part_id], unique: true
    add_check_constraint :inventory_parts, "current_stock >= 0", name: "inventory_parts_current_stock_non_negative"
    add_check_constraint :inventory_parts, "unit_cost_cents >= 0", name: "inventory_parts_unit_cost_non_negative"

    create_table :work_orders do |t|
      t.references :crew, null: false, foreign_key: true
      t.references :technician, null: false, foreign_key: true
      t.references :client, null: false, foreign_key: true
      t.string :reference_id, null: false
      t.date :work_date, null: false
      t.bigint :cogs_cents, null: false, default: 0
      t.string :sync_status, null: false, default: "processed"
      t.timestamps
    end
    add_index :work_orders, %i[crew_id reference_id], unique: true
    add_index :work_orders, %i[crew_id work_date]

    create_table :work_order_lines do |t|
      t.references :work_order, null: false, foreign_key: true
      t.references :part, null: false, foreign_key: true
      t.integer :quantity, null: false
      t.bigint :unit_cost_cents, null: false
      t.bigint :line_cogs_cents, null: false
      t.timestamps
    end
    add_check_constraint :work_order_lines, "quantity > 0", name: "work_order_lines_quantity_positive"

    create_table :restock_lists do |t|
      t.references :crew, null: false, foreign_key: true
      t.string :status, null: false, default: "active"
      t.timestamps
    end
    add_index :restock_lists, %i[crew_id status]
    add_index :restock_lists, :crew_id, unique: true, where: "status = 'active'", name: "idx_restock_lists_one_active_per_crew"

    create_table :restock_list_items do |t|
      t.references :restock_list, null: false, foreign_key: true
      t.references :part, null: false, foreign_key: true
      t.integer :quantity, null: false
      t.timestamps
    end
    add_index :restock_list_items, %i[restock_list_id part_id], unique: true
  end
end
