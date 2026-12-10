module HomeHelper
  # The headline of the card a shared link to the site shows, a line each.
  TAGLINE = [ "Keep shipping.", "Openstage does the showing." ].freeze
  # What the sign-in asks, under the landing's and /recap's GitHub buttons.
  # GitHub's screen lists Openstage as a new app with few users, so the note
  # says so before the click.
  SIGN_IN_ASKS = "GitHub shows Openstage as a new app and shares only your email. Your public repos show up on your stage, " \
                 "and you can hide any of them. Private ones only if you add them. Never posts to your X or other accounts.".freeze

  # The landing's headline turns through what Openstage does, each with what
  # the sample stage beside it counts then (home/_hero, SampleIsland): its
  # pill, the pill's word on a phone, the number and what it is. The
  # sample is made up, and the page says so.
  SAMPLE = [
    { id: "visits", verb: "counts site visits", pill: "Site visits", short: "Visits", big: "6,344", what: "site visits, last 30 days" },
    { id: "mrr", verb: "tracks MRR", pill: "MRR", short: "MRR", big: "$1,980", what: "MRR from 81 paying customers" },
    { id: "posts", verb: "drafts posts", pill: "Posts", short: "Posts", big: "14", what: "commits this week, drafted into a post" },
    { id: "launches", verb: "marks launches", pill: "Launches", short: "Launches", big: "5", what: "launches, since day 1" },
    { id: "commits", verb: "charts commits", pill: "Commits", short: "Commits", big: "199", what: "commits, last 30 days" }
  ].freeze

  # The draft the sample shows while the headline says posts, in the words
  # and buttons of a real one (dashboard/_draft_form).
  SAMPLE_DRAFT = {
    project: "trailnote", when: "this week", commits: "14 commits",
    post: "Shipped GPX export for trailnote this week. Offline maps now load in half the time, " \
          "and a full day on the trail no longer empties the battery by lunch.",
    ai: "AI wrote this from 14 commits to trailnote. Read it before it goes out under your name.",
    buttons: [ "Draft again", "Post entry", "Post to X" ]
  }.freeze

  # The landing's headline as a sentence, for a screen reader and a crawler:
  # its first verb.
  def sample_headline
    "Openstage #{SAMPLE.first[:verb]} for every project you build."
  end

  # SampleIsland's props: the turns and the draft, and the id of the
  # headline's verbs, which it turns with them.
  def sample_props(verbs:)
    { states: SAMPLE, draft: SAMPLE_DRAFT, verbs: verbs }
  end
end
