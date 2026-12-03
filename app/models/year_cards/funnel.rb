module YearCards
  # How the year's recap travels, for /admin: the builders in the scope who
  # opened theirs, downloaded a picture, clicked Post on X and had their
  # posted link opened, each builder once; then the visits that posted links
  # brought and the signups from them and from /recap. X never says whether
  # a post was sent, so a visited link is the proof of one.
  class Funnel
    Row = Data.define(:key, :label, :count)

    BUILDERS = {
      "year_card_opened" => "Opened their recap",
      "year_card_downloaded" => "Downloaded a picture",
      "year_card_post_clicked" => "Clicked Post on X",
      "year_card_visit" => "Had their posted link opened"
    }.freeze

    def initialize(builders, signups:, since:)
      @events = Event.since(since)
      @builders = builders
      @signups = signups
    end

    def rows
      counts = @events.where(name: BUILDERS.keys, user_id: @builders.select(:id)).group(:name).distinct.count(:user_id)
      BUILDERS.map { |name, label| Row.new(key: name, label: label, count: counts.fetch(name, 0)) } + [
        Row.new(key: "visits", label: "Visits from posted links", count: @events.named("ref_visit").where(detail: "card").count),
        Row.new(key: "card_signups", label: "Signups from posted links", count: @signups.where(signup_ref: "card").count),
        Row.new(key: "recap_signups", label: "Signups from /recap", count: @signups.where(signup_ref: "recap").count)
      ]
    end
  end
end
