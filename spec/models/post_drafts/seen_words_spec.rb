require "rails_helper"

RSpec.describe PostDrafts::SeenWords do
  def file(filename, patch)
    GithubGateway::CommitFile.new(filename: filename, additions: 1, deletions: 0, patch: patch)
  end

  def words(*files)
    described_class.from(files)
  end

  it "reads a template's text, a sentence over several lines as one, and leaves out comments, single words and removed lines" do
    patch = <<~PATCH
      @@ -1,3 +1,12 @@
       <div class="dt">
      +<%# The draft's note: what wrote it,
      +    and whose it becomes. %>
      +  <p class="dt-week"><span class="t">Draft</span>
      +    <span>AI wrote this from <b><%= pluralize(draft.commits_count, "commit") %></b> to <%= draft.github_repo.name %>. Read it first.</span></p>
      +  <button type="submit" class="os-btn2"
      +          data-turbo-submits-with="Drafting…">Draft again</button>
      +  <p class="os-p">
      +    When you ask for a draft, Openstage sends the project's name
      +    and its commits to Anthropic.
      +  </p>
      -  <button>Old words here</button>
       </div>
    PATCH

    expect(words(file("app/views/dashboard/_draft.html.erb", patch)))
      .to eq([ "AI wrote this from … to …. Read it first.", "Draft again", "When you ask for a draft, Openstage sends the project's name and its commits to Anthropic." ])
  end

  it "drops what came before the end of a comment or a code tag the hunk opened outside it, keeping a tag's labels" do
    patch = <<~PATCH
      @@ -10,4 +10,8 @@
           say, and the streak. Draft an entry beside Post entry,
      +    folded or open, while a project has commits to draft from. %>
      +<h2>This week</h2>
      +<%= f.text_field :post,
      +      placeholder: "Your post", class: "os-area dt-area" %>
    PATCH

    expect(words(file("app/views/dashboard/_box.html.erb", patch))).to eq([ "This week", "Your post" ])
  end

  it "reads a component's labelled strings and text after its tags, and code's messages, never its other strings" do
    tsx = <<~PATCH
      @@ -0,0 +1,7 @@
      +const STOPS = [
      +  { anchor: "entry", title: "Post what you build",
      +    text: "Write a line when you ship. It shows on your stage." },
      +]
      +export default function Tour() {
      +  return <p className="tour-card">{stop.text}</p>
      +}
    PATCH
    ruby = <<~PATCH
      @@ -1,2 +1,8 @@
      +    redirect_to dashboard_path, notice: "Entry posted. Edit it to add a link."
      +    errors.add(:base, "Pick a feature to draft from.")
      +    [ "Project: \#{@repo.name}", "Commits, oldest first:" ]
      +    # notice: "Not this one, it is a comment."
      +    where("entries.title ~* ?", "merge into")
      +    link_to "Back", root_path, class: "os-btn2 sm-hidden", title: "Back to your dashboard"
    PATCH

    expect(words(file("app/javascript/Tour.tsx", tsx), file("app/controllers/entries_controller.rb", ruby)))
      .to eq([ "Post what you build", "Write a line when you ship. It shows on your stage.", "Entry posted. Edit it to add a link.",
               "Pick a feature to draft from.", "Back to your dashboard" ])
  end

  it "reads a locale file's words, and nothing from tests, admin pages, styles, docs or a file with no patch" do
    seen = words(file("config/locales/en.yml", "@@ -1 +1,3 @@\n+en:\n+  empty_state: \"Nothing shipped yet\"\n"),
                 file("spec/requests/entries_spec.rb", "@@ -1 +1 @@\n+    expect(flash[:notice]).to eq(notice: \"Entry posted today.\")\n"),
                 file("app/views/admin/show.html.erb", "@@ -1 +1 @@\n+<p>Builders who used up a day</p>\n"),
                 file("app/assets/tailwind/application.css", "@@ -1 +1 @@\n+.dt-week { content: \"Draft note here\"; }\n"),
                 file("docs/guide.html", "@@ -1 +1 @@\n+<p>How to set it up</p>\n"),
                 file("app/assets/images/logo.png", nil))

    expect(seen).to eq([ "Nothing shipped yet" ])
  end

  it "keeps six at most, each once and cut at 140 characters" do
    patch = "@@ -0,0 +1,9 @@\n" + [ "Same words twice", "Same words twice", *(1..7).map { |n| "Line number #{n} here" } ].map { |text| "+<p>#{text}</p>\n" }.join
    long = "@@ -0,0 +1 @@\n+<p>#{'Long words ' * 20}</p>\n"

    expect(words(file("a.html", long), file("b.html", patch)).map(&:length).first).to eq(140)
    expect(words(file("b.html", patch))).to eq([ "Same words twice", *(1..5).map { |n| "Line number #{n} here" } ])
  end
end
