# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_06_03_000001) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "clients", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "crew_technicians", force: :cascade do |t|
    t.bigint "crew_id", null: false
    t.bigint "technician_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crew_id", "technician_id"], name: "index_crew_technicians_on_crew_id_and_technician_id", unique: true
    t.index ["crew_id"], name: "index_crew_technicians_on_crew_id"
    t.index ["technician_id"], name: "index_crew_technicians_on_technician_id"
  end

  create_table "crews", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "inventory_parts", force: :cascade do |t|
    t.bigint "crew_id", null: false
    t.bigint "part_id", null: false
    t.integer "current_stock", default: 0, null: false
    t.bigint "unit_cost_cents", default: 0, null: false
    t.integer "reorder_threshold", default: 0, null: false
    t.integer "reorder_quantity", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crew_id", "part_id"], name: "index_inventory_parts_on_crew_id_and_part_id", unique: true
    t.index ["crew_id"], name: "index_inventory_parts_on_crew_id"
    t.index ["part_id"], name: "index_inventory_parts_on_part_id"
    t.check_constraint "current_stock >= 0", name: "inventory_parts_current_stock_non_negative"
    t.check_constraint "unit_cost_cents >= 0", name: "inventory_parts_unit_cost_non_negative"
  end

  create_table "parts", force: :cascade do |t|
    t.string "sku"
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sku"], name: "index_parts_on_sku", unique: true, where: "(sku IS NOT NULL)"
  end

  create_table "restock_list_items", force: :cascade do |t|
    t.bigint "restock_list_id", null: false
    t.bigint "part_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["part_id"], name: "index_restock_list_items_on_part_id"
    t.index ["restock_list_id", "part_id"], name: "index_restock_list_items_on_restock_list_id_and_part_id", unique: true
    t.index ["restock_list_id"], name: "index_restock_list_items_on_restock_list_id"
  end

  create_table "restock_lists", force: :cascade do |t|
    t.bigint "crew_id", null: false
    t.string "status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crew_id", "status"], name: "index_restock_lists_on_crew_id_and_status"
    t.index ["crew_id"], name: "idx_restock_lists_one_active_per_crew", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["crew_id"], name: "index_restock_lists_on_crew_id"
  end

  create_table "technicians", force: :cascade do |t|
    t.string "name"
    t.string "email"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_technicians_on_email", unique: true, where: "(email IS NOT NULL)"
  end

  create_table "work_order_lines", force: :cascade do |t|
    t.bigint "work_order_id", null: false
    t.bigint "part_id", null: false
    t.integer "quantity", null: false
    t.bigint "unit_cost_cents", null: false
    t.bigint "line_cogs_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["part_id"], name: "index_work_order_lines_on_part_id"
    t.index ["work_order_id"], name: "index_work_order_lines_on_work_order_id"
    t.check_constraint "quantity > 0", name: "work_order_lines_quantity_positive"
  end

  create_table "work_orders", force: :cascade do |t|
    t.bigint "crew_id", null: false
    t.bigint "technician_id", null: false
    t.bigint "client_id", null: false
    t.string "reference_id", null: false
    t.date "work_date", null: false
    t.bigint "cogs_cents", default: 0, null: false
    t.string "sync_status", default: "processed", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_work_orders_on_client_id"
    t.index ["crew_id", "reference_id"], name: "index_work_orders_on_crew_id_and_reference_id", unique: true
    t.index ["crew_id", "work_date"], name: "index_work_orders_on_crew_id_and_work_date"
    t.index ["crew_id"], name: "index_work_orders_on_crew_id"
    t.index ["technician_id"], name: "index_work_orders_on_technician_id"
  end

  add_foreign_key "crew_technicians", "crews"
  add_foreign_key "crew_technicians", "technicians"
  add_foreign_key "inventory_parts", "crews"
  add_foreign_key "inventory_parts", "parts"
  add_foreign_key "restock_list_items", "parts"
  add_foreign_key "restock_list_items", "restock_lists"
  add_foreign_key "restock_lists", "crews"
  add_foreign_key "work_order_lines", "parts"
  add_foreign_key "work_order_lines", "work_orders"
  add_foreign_key "work_orders", "clients"
  add_foreign_key "work_orders", "crews"
  add_foreign_key "work_orders", "technicians"
end
