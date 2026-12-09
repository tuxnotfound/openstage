require "rails_helper"

# Who meets drafted posts (PostDraft::OPEN): shut, the owner alone and never in
# production; open, every builder, in production too.
RSpec.describe PostDraft do
  describe ".open_to?" do
    let(:owner) { build(:user, github_username: "tuxnotfound") }
    let(:builder) { build(:user, github_username: "nora") }

    def in_production
      allow(Rails.env).to receive(:production?).and_return(true)
    end

    context "when shut" do
      before { stub_const("PostDraft::OPEN", false) }

      it "is the owner's alone outside production" do
        expect([ described_class.open_to?(owner), described_class.open_to?(builder), described_class.open_to?(nil) ]).to eq([ true, false, false ])
      end

      it "is no one's in production, the owner's neither" do
        in_production

        expect([ described_class.open_to?(owner), described_class.open_to?(builder) ]).to eq([ false, false ])
      end
    end

    it "is every builder's when open, in production too" do
      stub_const("PostDraft::OPEN", true)
      in_production

      expect(described_class.open_to?(builder)).to be(true)
    end
  end
end
