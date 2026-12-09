require "rails_helper"
require "support/env_helper"

# The Friday email's offer of a drafted post (DRAFTED_POSTS_BUILD.md, Stage 2):
# beside "Log an entry", in the builder's own email only, when a project is
# offered for a draft as the email is made.
RSpec.describe WeeklyMailer, "drafted posts" do
  let(:builder) { create(:user, username: "maker", email: "mia@example.com") }
  let(:app) { create(:github_repo, user: builder, name: "app", full_name: "maker/app") }

  around { |example| with_env("ANTHROPIC_API_KEY" => "sk-test") { example.run } }
  # Open to every builder, as at launch (PostDraft::OPEN).
  before { stub_const("PostDraft::OPEN", true) }

  before do
    travel_to Time.utc(2026, 10, 23, 13) # a Friday, as the emails go out
    3.times { |i| create(:entry, user: builder, title: "Commit #{i}", repo_name: app.full_name, occurred_at: 1.day.ago) }
  end

  def bodies(mail)
    [ mail.html_part.body.to_s, mail.text_part.body.to_s ]
  end

  it "offers to draft an entry from the commits beside Log an entry, in both shapes" do
    html, text = bodies(described_class.week_ready(builder))

    expect(text).to include("Log an entry: https://openstage.dev/dashboard\nOr draft an entry from your commits: https://openstage.dev/dashboard")
    expect(html).to include('<a href="https://openstage.dev/dashboard" style="color: #43464D;">Log an entry</a>')
    expect(html).to include('or <a href="https://openstage.dev/dashboard" style="color: #43464D;">draft an entry from your commits</a>')
  end

  it "says nothing of drafts without a key" do
    with_env("ANTHROPIC_API_KEY" => "") do
      bodies(described_class.week_ready(builder)).each do |body|
        expect(body).to include("Log an entry")
        expect(body).not_to include("draft an entry")
      end
    end
  end

  it "says nothing of drafts when no project is offered" do
    app.update!(included: false)

    bodies(described_class.week_ready(builder)).each { |body| expect(body).not_to include("draft an entry") }
  end

  it "says nothing of drafts where the week's list has something in it" do
    create(:entry, user: builder, entry_type: "milestone", source: "manual", title: "Opened the beta", occurred_at: 1.day.ago)

    bodies(described_class.week_ready(builder)).each { |body| expect(body).not_to include("Log an entry", "draft an entry") }
  end

  it "leaves a follower's email as it was" do
    subscription = builder.subscriptions.create!(email: "reader@example.com", confirmed_at: 1.week.ago)

    bodies(described_class.digest(subscription)).each { |body| expect(body).not_to include("Log an entry", "draft an entry") }
  end
end
