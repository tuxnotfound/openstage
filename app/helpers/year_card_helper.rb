# Drawing a builder's year card (app/views/og_images/year.svg.erb) with the
# share cards' tools (ShareCardHelper).
module YearCardHelper
  # The card's colours: the app's tokens and project palette in each mode
  # (application.css, ProgressChart::Palette). A year card is drawn in
  # either, the builder's pick; the other share cards stay light.
  Theme = Data.define(:ground, :ink, :ink_2, :ink_3, :line, :accent, :projects)
  THEMES = {
    light: Theme.new(ground: "#FFFFFF", ink: "#0E0F12", ink_2: "#43464D", ink_3: "#666A73", line: "#E2E4E8",
                     accent: "#006B72", projects: ProgressChart::Palette::PROJECT_COLORS[:light]),
    dark: Theme.new(ground: "#0E0F12", ink: "#F3F4F6", ink_2: "#C5C8CE", ink_3: "#9499A2", line: "#2A2E35",
                    accent: "#45C9D1", projects: ProgressChart::Palette::PROJECT_COLORS[:dark])
  }.freeze

  def year_card_theme(name)
    THEMES.fetch(name&.to_sym, THEMES[:light])
  end

  # The figures beside the year's name, at most four: commits and active
  # days, then the longest streak, what shipped, what was published and the
  # projects, none that is zero and none the evidence already states
  # (Persona#fact). [number, words] each.
  def year_card_figures(facts, persona)
    streak = facts.streak&.days.to_i
    {
      commits: [ facts.commits, facts.commits == 1 ? "commit" : "commits" ],
      active_days: [ facts.active_days, facts.active_days == 1 ? "active day" : "active days" ],
      streak: ([ streak, "days in a row" ] if streak > 1),
      launches: [ facts.launches, "shipped" ],
      posts: [ facts.posts, "published" ],
      projects: [ facts.projects, facts.projects == 1 ? "project" : "projects" ]
    }.except(persona.fact).values.compact.select { |number, _| number.positive? }.first(4)
     .map { |number, words| [ number.to_fs(:delimited), words ] }
  end

  # The parts of the share bar: each project with a colour, then one part for
  # every project past the palette together, drawn in the card's line colour.
  # [x, width, colour] each.
  def year_card_bar(shares, theme:, x:, width:, gap:, min:)
    colored, rest = shares.partition { |share| year_card_color(share, theme) }
    parts = colored.map { |share| [ share.commits, year_card_color(share, theme) ] }
    parts << [ rest.sum(&:commits), theme.line ] if rest.any?
    share_card_segments(parts.map(&:first), x: x, width: width, gap: gap, min: min).zip(parts).map { |(px, pw), (_, color)| [ px, pw, color ] }
  end

  # X's compose box holding only the builder's stage, tagged card and with
  # the theme picked, so the post shows that card and Openstage writes no
  # word of it.
  def year_card_post_url(user, theme)
    stage = profile_url(user.username, ref: "card", theme: ("dark" if theme == "dark"))
    "https://twitter.com/intent/tweet?url=#{CGI.escape(stage)}"
  end

  # The recap page's Download and Post on X addresses for a theme: the
  # builder's own through YearCardClicksController, so a click is counted;
  # another builder's, as the owner opens it, straight to the picture and X.
  def year_card_buttons(user, theme, image:, own:)
    return [ image, year_card_post_url(user, theme) ] unless own

    %w[download post].map { |to| year_card_click_path(to, theme: ("dark" if theme == "dark")) }
  end

  # The address of the builder's stage, as a reader would type it and as
  # the emails and the username form print it.
  def year_card_address(user)
    "openstage.dev/#{user.username}"
  end

  # The three busiest projects under the share bar, each as [x, share,
  # "64%", name cut to fit], and the words for the rest as [x, words], nil
  # when there is no rest. The rest says "and 4 more projects", or "+211
  # more" where that would run past `right`.
  def year_card_legend(shares, x:, right:, size:)
    total = shares.sum(&:commits)
    letter = size * ShareCardHelper::LETTER.fetch(ShareCardHelper::SANS)
    items = shares.first(3).map do |share|
      percent = "#{(100.0 * share.commits / total).round}%"
      label, = share_card_fit(share.name, width: 240, sizes: [ size ])
      item = [ x, share, percent, label ]
      x += (share_card_color(share.rank) ? 30 : 0) + ((percent.length + 1 + label.length) * letter).round + 36
      item
    end
    more = shares.size - 3
    return [ items, nil ] unless more.positive?

    words = "and #{pluralize(more, 'more project')}"
    words = "+#{more} more" if x + (words.length * letter) > right
    [ items, [ x, words ] ]
  end

  # A project's colour in the theme; nil past the palette.
  def year_card_color(share, theme)
    theme.projects[share.rank] if share.rank
  end

  # The stage's chart (ProgressChart::Compare) over the card: each of its
  # lines as the stage draws it, from its WIDTH by HEIGHT box onto `width`
  # by `height` from `top` down. [d, colour] per line, the busiest last.
  def year_card_lines(chart, theme:, width:, height:, top: 0)
    across = width.to_f / ProgressChart::Compare::WIDTH
    down = (height - top).to_f / ProgressChart::Compare::HEIGHT
    Array(chart&.paths).map do |d, color_class|
      line = d.gsub(/-?[\d.]+ -?[\d.]+/) do |point|
        x, y = point.split.map(&:to_f)
        "#{(x * across).round(1)} #{(top + (y * down)).round(1)}"
      end
      [ line, year_card_class_color(color_class, theme) ]
    end
  end

  # A line's colour in the theme, from the class the stage gives it; ink for
  # a project past the palette that stands alone.
  def year_card_class_color(color_class, theme)
    place = color_class.to_s[/\Aos-project-(\d+)\z/, 1]
    place ? theme.projects[place.to_i - 1] : theme.ink
  end
end
