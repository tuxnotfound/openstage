# Drawing a builder's year card (app/views/og_images/year.svg.erb) with the
# share cards' tools (ShareCardHelper).
module YearCardHelper
  # The card's colours: the app's tokens and project palette in each mode
  # (application.css, ProgressChart::Palette). A year card is drawn in
  # either, the builder's pick; the other share cards stay light.
  Theme = Data.define(:ground, :ink, :ink_2, :ink_3, :line, :accent, :projects, :wash)
  THEMES = {
    light: Theme.new(ground: "#FFFFFF", ink: "#0E0F12", ink_2: "#43464D", ink_3: "#666A73", line: "#E2E4E8",
                     accent: "#006B72", projects: ProgressChart::Palette::PROJECT_COLORS[:light], wash: 0.2),
    dark: Theme.new(ground: "#0E0F12", ink: "#F3F4F6", ink_2: "#C5C8CE", ink_3: "#9499A2", line: "#2A2E35",
                    accent: "#45C9D1", projects: ProgressChart::Palette::PROJECT_COLORS[:dark], wash: 0.3)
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

  # How far a week's commits spread on the card's chart, in weeks: the
  # sigma of the Gaussian each week is averaged with. Drawn week by week,
  # one busy week stood over the whole card as a spike.
  YEAR_CARD_SPREAD = 3

  # Each project's commits per week across a box, each week averaged with
  # the weeks around it and drawn as a smooth curve, all on one scale, the
  # highest point at `top`, the busiest project drawn last so it sits on
  # top. [line, area, colour, busiest] each.
  def year_card_lines(shares, theme:, width:, height:, top: 0)
    series = shares.map { |share| year_card_smooth(share.weeks.size == 1 ? share.weeks * 2 : share.weeks) }
    high = [ series.flatten.max.to_f, 1 ].max
    shares.zip(series).reverse.map do |share, weeks|
      points = weeks.each_with_index.map { |n, i| [ i * width.to_f / (weeks.size - 1), height - (n / high * (height - top)) ] }
      line = year_card_curve(points)
      [ line, "#{line} L#{width} #{height} L0 #{height} Z", year_card_color(share, theme) || theme.ink, share == shares.first ]
    end
  end

  # Each week as the Gaussian-weighted average of the weeks around it; at
  # the ends, of the weeks there are.
  def year_card_smooth(weeks)
    weights = (-3 * YEAR_CARD_SPREAD..3 * YEAR_CARD_SPREAD).to_h { |k| [ k, Math.exp(-k * k / (2.0 * YEAR_CARD_SPREAD**2)) ] }
    weeks.each_index.map do |i|
      near = weights.select { |k, _| (i + k).between?(0, weeks.size - 1) }
      near.sum { |k, weight| weight * weeks[i + k] } / near.values.sum
    end
  end

  # A Catmull-Rom curve through the points, as an SVG path of cubic Béziers.
  def year_card_curve(points)
    ends = [ points.first, *points, points.last ]
    curves = (1...ends.size - 2).map do |i|
      (x0, y0), (x1, y1), (x2, y2), (x3, y3) = ends[i - 1..i + 2]
      [ x1 + (x2 - x0) / 6, y1 + (y2 - y0) / 6, x2 - (x3 - x1) / 6, y2 - (y3 - y1) / 6, x2, y2 ]
    end
    "M#{points.first.map { |n| n.round(1) }.join(' ')} " + curves.map { |c| "C#{c.map { |n| n.round(1) }.join(' ')}" }.join(" ")
  end
end
