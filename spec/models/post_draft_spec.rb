require "rails_helper"

# Who meets drafted posts (PostDraft::OPEN): shut, the owner alone, in
# production too; open, every builder.
RSpec.describe PostDraft do
  describe ".open_to?" do
    let(:owner) { build(:user, github_username: "tuxnotfound") }
    let(:builder) { build(:user, github_username: "nora") }

    def in_production
      allow(Rails.env).to receive(:production?).and_return(true)
    end

    context "when shut" do
      before { stub_const("PostDraft::OPEN", false) }

      it "is the owner's alone" do
        expect([ described_class.open_to?(owner), described_class.open_to?(builder), described_class.open_to?(nil) ]).to eq([ true, false, false ])
      end

      it "is the owner's alone in production too" do
        in_production

        expect([ described_class.open_to?(owner), described_class.open_to?(builder) ]).to eq([ true, false ])
      end
    end

    it "is every builder's when open, in production too" do
      stub_const("PostDraft::OPEN", true)
      in_production

      expect(described_class.open_to?(builder)).to be(true)
    end
  end

  describe "#waiting_on_x? and #missed_on_x?" do
    let(:draft) { create(:post_draft) }

    it "waits for 15 minutes from Post to X, then misses, and neither once posted or never sent" do
      expect([ draft.waiting_on_x?, draft.missed_on_x? ]).to eq([ false, false ])

      draft.x_sent_at = 14.minutes.ago
      expect([ draft.waiting_on_x?, draft.missed_on_x? ]).to eq([ true, false ])

      draft.x_sent_at = 16.minutes.ago
      expect([ draft.waiting_on_x?, draft.missed_on_x? ]).to eq([ false, true ])

      draft.entry = create(:entry, user: draft.user, source: "manual")
      expect([ draft.waiting_on_x?, draft.missed_on_x? ]).to eq([ false, false ])
    end
  end
end
