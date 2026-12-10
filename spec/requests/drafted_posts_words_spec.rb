require "rails_helper"

# The three pages whose words change with drafted posts (DRAFTED_POSTS_BUILD.md, Stage 2).
RSpec.describe "Drafted posts, the words that change", type: :request do
  # Open to every builder, as at launch (PostDraft::OPEN).
  before { stub_const("PostDraft::OPEN", true) }

  it "answers 'Does it post for me?' on the landing with the draft a builder asks for" do
    get "/"

    expect(response.body).to include("No. Openstage never posts to your X or other accounts, and never ranks or rewrites what you wrote. " \
                                     "When you ask, it drafts a post from your commits, and nothing goes out until you post it. " \
                                     "Share your stage wherever you like; it keeps itself current.")
  end

  it "tells llms.txt a builder can ask for a draft, and keeps that Openstage never ranks or rewrites" do
    get "/llms.txt"

    expect(response.body).to include("- Draft an entry about a project. An AI model writes it from the project's public " \
                                     "commits, and the builder edits it and posts it themselves.\n")
    expect(response.body).to include("Openstage never ranks or rewrites what a builder wrote.")
  end

  it "says on the privacy page, after Stripe's part, what a draft sends to Anthropic and what Openstage keeps" do
    get "/privacy"
    page = Nokogiri::HTML(response.body)
    parts = page.css("section h2").map(&:text)

    expect(parts.index("If you ask for a draft")).to eq(parts.index("If you connect Stripe") + 1)
    expect(page.at_css("section[aria-labelledby='if-you-ask-for-a-draft']").text.squish).to include(
      "When you ask for a draft, Openstage sends the project's name, the line about it, when it started and how many public commits " \
      "it has, and the titles, times, line and file counts and languages of its public commits for the period, with the words they " \
      "added where people see them, such as a button's label or a message, to Anthropic, whose " \
      "model writes the draft. Nothing private goes with them, and no email, token or key. Openstage keeps the draft and the number " \
      "of tokens it took."
    )
  end

  it "says on the privacy page that signing in with GitHub gives the X username on the profile, kept hidden" do
    get "/privacy"

    expect(Nokogiri::HTML(response.body).at_css("section[aria-labelledby='if-you-sign-in']").text.squish).to include(
      "Signing in with GitHub gives Openstage your GitHub username, name, avatar and email, the X username on your GitHub profile " \
      "if it names one, which stays hidden as one you give in Settings does, and a token to read your repositories' commits, " \
      "which it stores encrypted."
    )
  end

  it "says on the privacy page, where signing in is, what Post to X reads on X and what Openstage keeps" do
    get "/privacy"

    expect(Nokogiri::HTML(response.body).at_css("section[aria-labelledby='if-you-sign-in']").text.squish).to include(
      "The first time you use Post to X, on an entry or a draft, X asks you to let Openstage read your X account, and Openstage keeps " \
      "its username and X's id for it, and no key to it. Then Openstage reads your latest public posts on X through FxTwitter, a " \
      "public service that mirrors X, for up to 15 minutes, to find the post and put your entry on your stage, linked to it. " \
      "FxTwitter gets your X username and nothing else, and Openstage keeps the post's address and none of your other posts."
    )
  end
end
