require "rails_helper"

# Postgres compiles a query whose estimated cost passes jit_above_cost, and a
# stage's reads are estimated far above what they run (config/database.yml).
RSpec.describe "The database connection" do
  it "runs every query without JIT" do
    expect(ActiveRecord::Base.connection.select_value("SHOW jit")).to eq("off")
  end
end
