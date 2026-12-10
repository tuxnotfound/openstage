require "rails_helper"
require "support/env_helper"

# Post to X on an entry typed in the box: X's compose box in a tab of its
# own, the entry posted once the post is found on X, the box holding it till
# then (XSends::SendService).
RSpec.describe "Post to X, from the entry box", type: :request do
  include ActiveJob::TestHelper

  let(:user) { create(:user, username: "nora", x_username: "nora_ships", x_user_id: "77", x_connected_at: 1.day.ago) }
  let(:fields) do
    { entry: { entry_type: "shipped", title: "Shipped dark mode", body: "Every page follows the system.", url: "https://shipnote.app",
               repo_name: "nora/shipnote", occurred_at: "2026-12-10T14:02" } }
  end

  def box
    get dashboard_path
    Nokogiri::HTML(response.body).at_css(".dt-box")
  end

  it "sends a visitor to sign in, and keeps nothing" do
    post entries_path, params: fields.merge(to_x: "1")

    expect(response).to redirect_to(root_path)
    expect(XSend.count).to eq(0)
  end

  context "signed in" do
    before { sign_in_as(user) }

    it "posts nothing yet: keeps the box as sent, looks for the post on X, and sends the tab to X's compose box" do
      post entries_path, params: fields.merge(to_x: "1")

      expect(response).to have_http_status(:see_other)
      expect(response.location).to eq("https://x.com/intent/tweet?text=Shipped+dark+mode%0A%0AEvery+page+follows+the+system.%0A%0Ahttps%3A%2F%2Fshipnote.app")
      expect(Entry.count).to eq(0)
      x_send = XSend.sole
      expect(x_send).to have_attributes(user: user, post_draft: nil, entry: nil)
      expect(x_send.fields).to include("title" => "Shipped dark mode", "repo_name" => "nora/shipnote")
      expect(FindOnXJob).to have_been_enqueued.with(x_send.id, x_send.sent_at.iso8601(6))
    end

    it "refuses what Post entry refuses, and keeps nothing" do
      post entries_path, params: fields.deep_merge(entry: { title: "" }, to_x: "1")

      expect(response).to redirect_to(dashboard_path)
      expect(flash[:alert]).to eq("Title can't be blank")
      expect(XSend.count).to eq(0)
    end

    context "the first time, with the builder's X account not read" do
      let(:token_url) { "https://api.x.com/2/oauth2/token" }
      let(:me_url) { "https://api.x.com/2/users/me" }
      let(:json) { { "Content-Type" => "application/json" } }

      around { |example| with_env("X_CLIENT_ID" => "client", "X_CLIENT_SECRET" => "secret") { example.run } }

      before { user.update!(x_username: "typed_by_hand") }

      def go_to_x_page
        post entries_path, params: fields.merge(to_x: "1")
        Rack::Utils.parse_query(URI(response.location).query)
      end

      it "sends the tab to X's page that asks to read the account, keeping the entry for X" do
        query = go_to_x_page

        expect(response).to have_http_status(:see_other)
        expect(response.location).to start_with("https://x.com/i/oauth2/authorize?")
        expect(query).to include("response_type" => "code", "client_id" => "client", "redirect_uri" => "http://www.example.com/x_account/callback",
                                 "scope" => "tweet.read users.read", "code_challenge_method" => "S256")
        expect([ query["state"].size, query["code_challenge"].size ]).to eq([ 32, 43 ])
        expect(XSend.sole).to have_attributes(user: user, entry: nil)
      end

      it "reads the account X sends back, then goes on to X's compose box with the entry" do
        state = go_to_x_page["state"]
        stub_request(:post, token_url).with(basic_auth: %w[client secret], body: hash_including("code" => "c0de", "grant_type" => "authorization_code"))
          .to_return(status: 200, headers: json, body: { token_type: "bearer", access_token: "t0ken" }.to_json)
        stub_request(:get, me_url).with(headers: { "Authorization" => "Bearer t0ken" })
          .to_return(status: 200, headers: json, body: { data: { id: "2244994945", name: "Nora", username: "Nora_Ships" } }.to_json)

        get callback_x_account_path, params: { code: "c0de", state: state }

        expect(response.location).to eq("https://x.com/intent/tweet?text=Shipped+dark+mode%0A%0AEvery+page+follows+the+system.%0A%0Ahttps%3A%2F%2Fshipnote.app")
        expect(user.reload).to have_attributes(x_user_id: "2244994945", x_username: "Nora_Ships", show_x_username: false, x_connected?: true)
      end

      it "reads nothing when X's page was refused, or the answer is not the one it sent the builder away for, and says so in the box" do
        state = go_to_x_page["state"]
        get callback_x_account_path, params: { error: "access_denied", state: state }

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:alert]).to eq("Your X account wasn't connected.")
        expect(box.at_css("form.dt-form.open [data-x-unread]").text).to eq("Your X account isn't connected. Post to X connects it.")

        go_to_x_page
        get callback_x_account_path, params: { code: "c0de", state: "someone-elses" }
        expect(flash[:alert]).to eq("Your X account wasn't connected.")
        expect(user.reload).to have_attributes(x_user_id: nil, x_username: "typed_by_hand")
        expect(WebMock).not_to have_requested(:post, token_url)
      end

      it "refuses while X's page cannot read the account, keeping nothing" do
        with_env("X_CLIENT_ID" => "", "X_CLIENT_SECRET" => "") { post entries_path, params: fields.merge(to_x: "1") }

        expect(flash[:alert]).to eq("Post to X isn't set up yet.")
        expect(XSend.count).to eq(0)
      end
    end

    it "holds the box open, filled in as sent, while the post is looked for on X, the page coming again" do
      post entries_path, params: fields.merge(to_x: "1")
      html = box

      expect(html["data-composer-held-value"]).to eq("true")
      form = html.at_css("form.dt-form.open[action='/entries']")
      expect(form.at_css("input[name='x_send_id']")["value"]).to eq(XSend.sole.id.to_s)
      expect(form.at_css("input[name='entry[entry_type]'][checked]")["value"]).to eq("shipped")
      expect(%w[title url repo_name occurred_at].map { |name| form.at_css("input[name='entry[#{name}]']")["value"] })
        .to eq([ "Shipped dark mode", "https://shipnote.app", "nora/shipnote", "2026-12-10T14:02" ])
      expect(form.at_css("textarea[name='entry[body]']").text.strip).to eq("Every page follows the system.")
      wait = form.at_css(".dt-send > .dt-week [data-x-wait]")
      expect([ wait.text, wait["data-controller"] ]).to eq([ "Looking for your post on X. Once it's there, the entry goes on your stage.", "reload" ])
      expect(form.css(".dt-send > .dt-acts > *").map { |part| [ part["class"], part["value"] || part.text.squish, part["form"] ] })
        .to eq([ [ "os-btn2", "Clear", "x-send-clear" ], [ "os-btn2", "1", nil ], [ "os-btn", "Post entry", nil ] ])
      clear = html.at_css("form#x-send-clear[hidden]")
      expect([ clear["action"], clear.at_css("input[name='_method']")["value"] ]).to eq([ "/x_sends/#{XSend.sole.id}", "delete" ])
    end

    it "says the post was not found once its time on X is over, the box held still" do
      post entries_path, params: fields.merge(to_x: "1")
      travel 16.minutes
      form = box.at_css("form.dt-form.open")

      expect(form.at_css(".dt-send > .dt-week [data-x-missed]").text).to eq("Your post wasn't found on X. Post entry puts it on your stage.")
      expect(form.css("[data-controller='reload']")).to be_empty
    end

    it "puts the held entry on the stage with Post entry, as it then stands, and closes what was sent" do
      post entries_path, params: fields.merge(to_x: "1")
      post entries_path, params: fields.deep_merge(entry: { title: "Dark mode is live" }, x_send_id: XSend.sole.id)

      expect(response).to redirect_to(dashboard_path)
      expect(flash[:notice]).to eq("Entry posted.")
      expect(XSend.sole.entry).to have_attributes(user: user, source: "manual", title: "Dark mode is live")
      expect(box.at_css("form.dt-form.open, [data-x-wait]")).to be_nil
    end

    it "sends the held entry again with Post to X, starting over" do
      post entries_path, params: fields.merge(to_x: "1")
      travel 20.minutes
      post entries_path, params: fields.deep_merge(entry: { title: "Dark mode is live" }, to_x: "1", x_send_id: XSend.sole.id)

      expect(XSend.sole).to have_attributes(sent_at: be_within(1.second).of(Time.current), fields: include("title" => "Dark mode is live"))
      expect(box.at_css("[data-x-wait]")).to be_present
    end

    it "takes no other builder's send for the box's, posting the entry as typed" do
      other = create(:x_send)
      post entries_path, params: fields.merge(x_send_id: other.id)

      expect(other.reload.entry).to be_nil
      expect(Entry.sole).to have_attributes(user: user, title: "Shipped dark mode")
    end

    describe "Clear" do
      it "takes the entry out of the box, and Openstage looks for it on X no more" do
        post entries_path, params: fields.merge(to_x: "1")
        delete x_send_path(XSend.sole)

        expect(response).to redirect_to(dashboard_path)
        expect(XSend.count).to eq(0)
        expect(box.at_css("form.dt-form.open")).to be_nil
      end

      it "does not find another builder's send, a draft's, or one already on the stage" do
        draft = create(:post_draft, user: user)
        sends = [ create(:x_send), create(:x_send, user: user, post_draft: draft),
                  create(:x_send, user: user, entry: create(:entry, user: user, source: "manual")) ]

        sends.each do |x_send|
          delete x_send_path(x_send)
          expect(response).to have_http_status(:not_found)
        end
        expect(XSend.count).to eq(3)
      end
    end
  end
end
