require "rails_helper"

RSpec.describe ChartFilterHelper, type: :helper do
  def view(drawn, keys = %w[commits mrr visits])
    { drawn: drawn, numbers: keys.map { |key| { key: key } } }
  end

  it "reads out a builder's page's number drawn in lines, else the one in bars, else its first" do
    expect(helper.chart_read_number(view(%w[commits visits]))).to eq(key: "visits")
    expect(helper.chart_read_number(view(%w[commits]))).to eq(key: "commits")
    expect(helper.chart_read_number(view([]))).to eq(key: "commits")
    expect(helper.chart_read_number(view([], []))).to be_nil
  end

  it "draws a pill's number over the page's bars, or the bars alone" do
    expect(helper.chart_show_picked(view(%w[commits]), "mrr")).to eq(%w[commits mrr])
    expect(helper.chart_show_picked(view(%w[commits visits]), "commits")).to eq(%w[commits])
    expect(helper.chart_show_picked(view(%w[visits], %w[mrr visits]), "mrr")).to eq(%w[mrr])
  end

  it "colours an arrow up or down, and leaves no change uncoloured" do
    expect([ helper.chart_tone(true), helper.chart_tone(false), helper.chart_tone(nil) ]).to eq([ "text-up", "text-down", nil ])
  end
end
