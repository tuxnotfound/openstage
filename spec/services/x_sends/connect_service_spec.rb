require "rails_helper"

RSpec.describe XSends::ConnectService do
  let(:user) { create(:user, x_username: "typed_by_hand") }
  let(:account) { XGateway::Account.new(id: "2244994945", username: "Nora_Ships") }

  def service(**overrides)
    described_class.new(user: user, code: "c0de", state: "s1", sent_state: "s1", verifier: "v1", redirect_uri: "https://openstage.test/x_account/callback",
                        **overrides)
  end

  it "takes the account's id and username from X, hidden as before, and keeps no token" do
    allow(XGateway).to receive(:account).with(code: "c0de", verifier: "v1", redirect_uri: "https://openstage.test/x_account/callback").and_return(account)

    freeze_time do
      expect(service.call).to be(true)
      expect(user.reload).to have_attributes(x_user_id: "2244994945", x_username: "Nora_Ships", x_connected_at: Time.current, show_x_username: false)
    end
  end

  it "refuses a refusal on X's page, another answer than the one it sent the builder away for, or none" do
    allow(XGateway).to receive(:account)

    [ { code: nil }, { state: "s2" }, { sent_state: nil }, { verifier: nil } ].each do |overrides|
      expect(service(**overrides).tap(&:call).errors.full_messages).to eq([ "Your X account wasn't connected." ])
    end
    expect(XGateway).not_to have_received(:account)
    expect(user.reload.x_user_id).to be_nil
  end

  it "says so, and reports it, when X does not take the code" do
    allow(XGateway).to receive(:account).and_raise(ApplicationGateway::ClientError.new(status: 400))
    allow(Rails.error).to receive(:report)

    expect(service.tap(&:call).errors.full_messages).to eq([ "Your X account wasn't connected." ])
    expect(Rails.error).to have_received(:report).with(an_instance_of(ApplicationGateway::ClientError), handled: true)
  end
end
