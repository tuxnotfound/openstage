require "rails_helper"

RSpec.describe "The dashboard's tour", type: :request do
  let(:user) { create(:user, username: "builder", github_username: "builder") }

  def project!(name = "shipnote")
    repo = create(:github_repo, user: user, name: name, full_name: "builder/#{name}")
    create(:entry, user: user, repo_name: repo.full_name, occurred_at: 2.days.ago)
    repo
  end

  def tour_props
    script = Nokogiri::HTML(response.body).at_css("#dashboard-tour-props")
    script && JSON.parse(script.text)
  end

  describe "on the dashboard" do
    before { sign_in_as(user) }

    it "waits for the first sync, then shows its first five stops in order, pointing at the parts the page marks" do
      project!
      log = create(:sync_log, user: user, status: "running")

      get "/dashboard"
      expect(tour_props).to be_nil

      log.update!(status: "success")
      get "/dashboard"

      expect(tour_props.values_at("path", "count")).to eq([ "/dashboard/tour", 6 ])
      expect(tour_props["stops"].map { |stop| stop.values_at("anchor", "stop", "step", "skip", "action") })
        .to eq([ [ "entry", 1, "shown", "skip_1", "next" ], [ "stage", 2, "saw_2", "skip_2", "next" ], [ "pin", 3, "saw_pin", "skip_pin", "next" ],
                 [ "project", 4, "saw_3", "skip_3", "open" ], [ "setup", 5, "opened", "skip_4", "click" ] ])
      expect(tour_props["stops"][2].values_at("fallback", "title")).to eq([ "projects", "Pin your main projects" ])
      expect(tour_props["stops"].last).to include("fallback" => "numbers", "until" => "setup")
      expect(tour_props["words"]).to eq("next" => "Next", "skip" => "Skip", "done" => "Done")
      expect(Nokogiri::HTML(response.body).css("[data-tour='entry']").size).to eq(1)
    end

    it "waits for a project to point at" do
      create(:sync_log, user: user)

      get "/dashboard"

      expect(tour_props).to be_nil
    end

    it "never shows once its builder has ended it" do
      project!
      create(:sync_log, user: user)
      user.update!(tour_ended_at: 1.minute.ago)

      get "/dashboard"

      expect(tour_props).to be_nil
    end
  end

  describe "PATCH /dashboard/tour" do
    before do
      travel_to Time.utc(2026, 12, 3, 12)
      sign_in_as(user)
    end

    it "counts each stop as it shows, once a day, and keeps it showing" do
      2.times { %w[shown saw_2 saw_3].each { |step| patch "/dashboard/tour", params: { step: step }, as: :json } }

      expect(response).to have_http_status(:no_content)
      expect(Event.where(user: user, name: "tour").order(:id).pluck(:detail)).to eq(%w[shown saw_2 saw_3])
      expect(user.reload.tour_ended_at).to be_nil
    end

    it "ends it on a Skip, at the stop it was pressed" do
      patch "/dashboard/tour", params: { step: "skip_2" }, as: :json

      expect(response).to have_http_status(:no_content)
      expect(Event.where(user: user, name: "tour").pluck(:detail)).to eq(%w[skip_2])
      expect(user.reload.tour_ended_at).to eq(Time.current)
    end

    it "counts a project's numbers opened at its third stop, and keeps it showing" do
      patch "/dashboard/tour", params: { step: "opened" }, as: :json

      expect(response).to have_http_status(:no_content)
      expect(Event.where(user: user, name: "tour").pluck(:detail)).to eq(%w[opened])
      expect(user.reload.tour_ended_at).to be_nil
    end

    it "counts the click on Set up site visits at its fourth stop, and keeps it open for its fifth" do
      patch "/dashboard/tour", params: { step: "setup" }, as: :json

      expect(response).to have_http_status(:no_content)
      expect(Event.where(user: user, name: "tour").pluck(:detail)).to eq(%w[setup])
      expect(user.reload.tour_ended_at).to be_nil
    end

    it "ends it as its fifth stop shows" do
      patch "/dashboard/tour", params: { step: "finished" }, as: :json

      expect(response).to have_http_status(:no_content)
      expect(user.reload.tour_ended_at).to eq(Time.current)
    end

    it "keeps the time it first ended" do
      user.update!(tour_ended_at: 1.day.ago)

      patch "/dashboard/tour", params: { step: "skip_1" }, as: :json

      expect(user.reload.tour_ended_at).to eq(1.day.ago)
    end

    it "refuses a step it does not have, and counts nothing" do
      patch "/dashboard/tour", params: { step: "skip_9" }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(Event.where(name: "tour")).to be_empty
      expect(user.reload.tour_ended_at).to be_nil
    end
  end

  describe "on Set up site visits" do
    before { sign_in_as(user) }

    it "shows its last stop alone, at the steps, once its builder reached Set up site visits" do
      project!
      get "/dashboard/site-visits"
      expect(tour_props).to be_nil

      Event.track("tour", user: user, detail: "opened")
      get "/dashboard/site-visits"

      expect(tour_props["count"]).to eq(6)
      expect(tour_props["stops"].map { |stop| stop.values_at("anchor", "stop", "step", "action") }).to eq([ [ "steps", 6, "finished", "done" ] ])
      expect(Nokogiri::HTML(response.body).css("[data-tour='steps'] #site-setup-props").size).to eq(1)
    end

    it "never shows it once its builder has ended the tour" do
      project!
      Event.track("tour", user: user, detail: "opened")
      user.update!(tour_ended_at: 1.minute.ago)

      get "/dashboard/site-visits"

      expect(tour_props).to be_nil
    end
  end

  it "asks a visitor to sign in first, and counts nothing" do
    patch "/dashboard/tour", params: { step: "shown" }, as: :json

    expect(response).to redirect_to(root_path)
    expect(Event.where(name: "tour")).to be_empty
  end
end
