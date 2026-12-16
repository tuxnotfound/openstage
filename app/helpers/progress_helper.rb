module ProgressHelper
  # The public page's own params: its chart filter's (Progress::Filter).
  PROGRESS_PARAMS = %i[range show projects].freeze
  RANGES = { "30d" => "30 days", "90d" => "90 days", "12m" => "12 months", "all" => "All time" }.freeze
  # An entry's badge (TallyService::Item#badge) in words, as What's new and
  # the chart's marks write it.
  BADGE_WORDS = { milestone: "Milestone", shipped: "Shipped", published: "Published" }.freeze

  # A builder's page's counts as visitors read them, each only while it has
  # any: "3 entries", "1 project".
  def progress_counts(entries:, projects:, milestones:)
    { "entry" => entries, "project" => projects, "milestone" => milestones }.filter_map { |word, count| pluralize(count, word) if count.positive? }
  end

  # Whether a builder's pages end on the button that makes a visitor's own
  # stage: never for a member, who has one; never on Pro, which removes it,
  # but on the landing's demo stage, Openstage's own.
  def invites_to_make_own?(user)
    !user_signed_in? && (!user.pro? || user.username == DemoPage.username)
  end

  # This page with some of its params changed; nil drops one.
  def progress_view_path(user, **changes)
    kept = params.permit(*PROGRESS_PARAMS).to_h.symbolize_keys
    profile_path(user.username, **kept.merge(changes).compact_blank)
  end

  # A project's own page, by the repo's name without its owner. project: a
  # Progress::Projects::Project or a card.
  def project_page_for(user, project, **params)
    project_page_path(user.username, project.repo.split("/").last, **params)
  end

  # The class that gives marks a project's colour (ProgressChart::Palette);
  # nil past the palette, where its marks are left out.
  def project_class(rank)
    ProgressChart::Palette.project_class(rank)
  end

  # The class of an entry's badge: its project's colour, ink for no project
  # and past the palette; on a project's own page (lone), the colour it
  # stands alone in.
  def badge_class(project, lone: false)
    return ProgressChart::Palette.alone_class(project&.rank) if lone

    (project_class(project.rank) if project) || ProgressChart::Palette::INK_CLASS
  end

  # A project's stars or weekly downloads as its card says them, the count
  # bold: "26 stars", "12,480 weekly downloads" (Projects::Facts).
  def project_fact(key, count)
    word = Projects::Facts.find(key).one
    safe_join([ tag.span(number_with_delimiter(count), class: "os-num font-bold text-ink"), " ", word.pluralize(count) ])
  end

  # "today", "yesterday", "3 days ago", "5 weeks ago", "4 months ago".
  def progress_ago(date, today = Date.current)
    days = (today - date).to_i
    return "today" if days <= 0
    return "yesterday" if days == 1
    return "#{days} days ago" if days < 14
    return "#{(days / 7.0).round} weeks ago" if days < 60

    "#{(days / 30.4).round} months ago"
  end

  # A project card's weekly commits as bars (ProgressChart::Bars), as its
  # stage's chart draws commits: one path in a box 400 by 56, on the
  # project's own scale. Every card spaces the cards' 52 weeks alike, this
  # week at the right, so a project younger than them shows its weeks at
  # the right and its bars stand as wide as any other card's.
  def progress_spark_bars(weeks, width: 400, height: 56)
    high = [ weeks.max.to_i, 1 ].max * 1.1
    slots = [ weeks.size, Progress::SummarizeService::WEEKS ].max
    step = width.to_f / slots
    ProgressChart::Bars.d(weeks.map(&:to_f), nil, x: ->(i) { step * (slots - weeks.size + i + 0.5) }, y: ->(count) { height - (count / high * height) },
                                                  width: ProgressChart::Bars.width(step))
  end

  # The same weeks as [line, area] paths, as the share cards draw them, in a
  # box 400 by 56 unless told otherwise.
  def progress_sparkline(weeks, width: 400, height: 56)
    weeks *= 2 if weeks.size == 1
    high = [ weeks.max.to_i, 1 ].max * 1.1
    points = weeks.each_with_index.map { |n, i| [ i * width.to_f / [ weeks.size - 1, 1 ].max, height - (n / high * height) ] }
    line = points.each_with_index.map { |(x, y), i| "#{i.zero? ? 'M' : 'L'}#{x.round(1)} #{y.round(1)}" }.join(" ")
    [ line, "#{line} L#{width} #{height} L0 #{height} Z" ]
  end

  # "+3", "−2" or "±0" against the period before, and whether it went up;
  # nil without one.
  def progress_delta(current, previous)
    return if previous.nil?

    change = current - previous
    text = if change.positive? then "+#{change}" elsif change.negative? then "−#{change.abs}" else "±0" end
    [ text, change.positive? ]
  end

  # "19 entries in the last 12 months have no project." for the builder's
  # tag line. labels: the window's (Progress::WindowLabels).
  def progress_untagged_line(count, labels)
    "#{pluralize(count, 'entry')} #{labels.word} #{count == 1 ? 'has' : 'have'} no project."
  end

  # The projects a tag row offers first: those in view, then those with
  # commits that day, busiest first.
  def progress_tag_choices(item, section)
    projects = section.tally.projects
    day = section.tally.day_counts.fetch(item.date, {}).select { |repo, _n| repo }.sort_by { |repo, n| [ -n, repo ] }
    choices = section.selected.map { |project| [ project, nil ] }
    choices + day.filter_map do |repo, n|
      project = projects.find(repo)
      [ project, n ] if project && section.selected.exclude?(project)
    end
  end

  def progress_run_in(item, section)
    names = section.tally.projects.all.map(&:name)
    Progress::RunIn.capped(Progress::RunIn.of(item.title, item.body, names))
  end
end
