# Drawing a builder's year card (app/views/og_images/year.svg.erb) with the
# share cards' tools (ShareCardHelper).
module YearCardHelper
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
  def year_card_bar(shares, x:, width:, gap:, min:)
    colored, rest = shares.partition { |share| share_card_color(share.rank) }
    parts = colored.map { |share| [ share.commits, share_card_color(share.rank) ] }
    parts << [ rest.sum(&:commits), ShareCardHelper::LINE ] if rest.any?
    share_card_segments(parts.map(&:first), x: x, width: width, gap: gap, min: min).zip(parts).map { |(px, pw), (_, color)| [ px, pw, color ] }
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

  # Each project's commits per week across a box, all on one scale, the
  # busiest drawn last so it sits on top. [line, area, colour, busiest] each.
  def year_card_lines(shares, width:, height:)
    high = [ shares.flat_map(&:weeks).max.to_i, 1 ].max * 1.1
    shares.reverse.map do |share|
      weeks = share.weeks.size == 1 ? share.weeks * 2 : share.weeks
      points = weeks.each_with_index.map { |n, i| [ i * width.to_f / [ weeks.size - 1, 1 ].max, height - (n / high * height) ] }
      line = points.each_with_index.map { |(px, py), i| "#{i.zero? ? 'M' : 'L'}#{px.round(1)} #{py.round(1)}" }.join(" ")
      [ line, "#{line} L#{width} #{height} L0 #{height} Z", share_card_color(share.rank) || ShareCardHelper::INK, share == shares.first ]
    end
  end
end
