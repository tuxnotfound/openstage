require "rails_helper"

RSpec.describe ReadDownloadsFanoutJob do
  it "reads every project with an npm package, except a deleted builder's" do
    kept = create(:github_repo, npm_package: "tool")
    create(:github_repo)
    create(:github_repo, npm_package: "gone", user: create(:user, deleted_at: Time.current))

    expect { described_class.perform_now }.to have_enqueued_job(ReadDownloadsJob).with(kept.id).exactly(:once)
  end
end
