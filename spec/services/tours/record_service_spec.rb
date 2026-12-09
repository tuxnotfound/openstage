require "rails_helper"

RSpec.describe Tours::RecordService do
  let(:user) { create(:user) }

  before { travel_to Time.utc(2026, 12, 3, 12) }

  it "counts a step, and ends the tour on a skip or at its fifth stop" do
    %w[shown saw_2 saw_3 opened setup].each { |step| expect(described_class.new(user: user, step: step).call).to be(true) }
    expect(user.reload.tour_ended_at).to be_nil

    expect(described_class.new(user: user, step: "skip_3").call).to be(true)
    expect(user.reload.tour_ended_at).to eq(Time.current)
    expect(Event.where(user: user, name: "tour").order(:detail).pluck(:detail)).to eq(%w[opened saw_2 saw_3 setup shown skip_3])

    other = create(:user)
    described_class.new(user: other, step: "finished").call
    expect(other.reload.tour_ended_at).to eq(Time.current)
  end

  it "refuses a step the tour does not have" do
    service = described_class.new(user: user, step: "skip_5")

    expect(service.call).to be(false)
    expect(service.errors[:step]).to be_present
    expect(Event.where(name: "tour")).to be_empty
  end

  it "refuses without a builder" do
    service = described_class.new(user: nil, step: "shown")

    expect(service.call).to be(false)
    expect(service.errors[:user]).to be_present
  end
end
