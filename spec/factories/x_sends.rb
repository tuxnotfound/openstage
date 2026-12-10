FactoryBot.define do
  factory :x_send do
    association :user
    sent_at { Time.current }
    fields do
      { "entry_type" => "milestone", "title" => "Shipped dark mode", "body" => "", "url" => "", "repo_name" => "",
        "occurred_at" => "2026-12-10T14:02" }
    end
  end
end
