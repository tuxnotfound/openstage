FactoryBot.define do
  factory :post_draft_grouping do
    association :user
    github_repo { association :github_repo, user: user }
    commit_ids { [] }
    features { [] }
    input_tokens { 1_210 }
    output_tokens { 38 }
  end
end
