FactoryBot.define do
  factory :post_draft do
    association :user
    github_repo { association :github_repo, user: user }
    status { "drafted" }
    text { "Readers can now get a weekly digest. It goes out on Mondays." }
    period_start { 7.days.ago }
    period_end { Time.current }
    commits_count { 16 }
    input_tokens { 9_943 }
    output_tokens { 307 }
  end
end
