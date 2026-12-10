# A chart filter's first paint on every chart page, which works without the
# chart's script: a number toggle, a window pill and a project's box, Only
# and Show all each link to the view they switch to, and each number wears
# its line. view: a ChartFilterSerializer's attributes.
module ChartFilterHelper
  # What a builder is asked to do under a chart with nothing to draw, on their
  # own pages alone: a visitor can connect nothing here. repo: a project's page's;
  # steps: the ones the page asks (Progress::ChartStep).
  def chart_step(user, view, repo: nil, steps: Progress::ChartStep::STEPS)
    return unless current_user == user

    case Progress::ChartStep.new(user, repo: repo, nothing_shown: view[:numbers].empty?, steps: steps).key
    when :repos then { text: "Connect your repos to see your commits here.", label: "Connect GitHub", href: new_github_installation_path }
    when :hidden then { text: "You hide every number here.", label: "Choose what shows", href: repo ? edit_project_path(repo) : dashboard_path }
    when :site then { text: "Connect your site to count its visits.", label: "Set up site visits", href: site_visits_setup_path(project: repo&.id) }
    when :stripe then { text: "Connect Stripe to show your MRR.", label: "Connect Stripe", href: settings_path(tab: "integrations", project: repo&.id) }
    end
  end

  # A number's line by its place in the line order: solid, dotted, dashed.
  LINE_DASHES = [ nil, "2 9", "14 10" ].freeze
  # The same three as a toggle's or a column's sample.
  KEY_DASHES = [ nil, "0.1 5.5", "7 4.5" ].freeze
  # The line of a number drawn in bars, whose sample is bars too.
  BARS = -1
  # A builder's page's chart, as tall as the landing's sample lets it be
  # (filter/ProgressIsland has the same).
  STAGE_HEIGHT = "h-[260px] md:h-[360px]".freeze
  # How strong its bars stand under lines, as the sample's (filter/CompareChart).
  STAGE_BARS = 0.42

  # A dashboard eye's title (charts/_eye): whether visitors see it, and what
  # a click does, as the chart's script words it (eyeTitle).
  def eye_title(on)
    on ? "Visitors see it on your stage. Click to hide it." : "Only you see it. Click to show it on your stage."
  end

  # The view's params with some changed, for a link: the window, the numbers
  # drawn in line order and the projects in view, each left out at the
  # page's default.
  def chart_params(view, default_range:, **changes)
    range = changes.fetch(:range, view[:range])
    show = changes.fetch(:show, view[:drawn])
    projects = changes.fetch(:projects, view[:selected])
    { range: (range unless range == default_range), show: (show.join(",") unless show == view[:default_show]),
      projects: projects.presence&.join(",") }
  end

  # The numbers drawn once a toggle is clicked; nil when the click cannot
  # change them, as the last number drawn stays and three is the most.
  def chart_show_toggled(view, key)
    drawn = view[:drawn]
    if drawn.include?(key)
      drawn - [ key ] if drawn.size > 1
    elsif drawn.size < Progress::DrawService::MAX_DRAWN
      drawn + [ key ]
    end
  end

  # The number a builder's page reads out big (charts/_readout): the first
  # drawn in lines, else the first drawn.
  def chart_read_number(view)
    key = (view[:drawn] - Progress::Numbers::BARS).first || view[:drawn].first
    view[:numbers].find { |number| number[:key] == key } || view[:numbers].first
  end

  # The numbers drawn once a builder's page's pill is clicked, as the
  # landing's sample draws them: one in bars alone, or one in lines over the
  # bars of any the page has in bars.
  def chart_show_picked(view, key)
    return [ key ] if Progress::Numbers::BARS.include?(key)

    view[:numbers].pluck(:key).select { |each| Progress::Numbers::BARS.include?(each) } + [ key ]
  end

  # The projects in view once a row's box is clicked, none for all of them;
  # nil when the last one in view would go.
  def chart_projects_toggled(view, key)
    all = view[:table][:rows].select { |row| row[:drawable] }.pluck(:key)
    in_view = view[:selected].presence || all
    after = in_view.include?(key) ? in_view - [ key ] : all & (in_view + [ key ])
    return if after.empty?

    after.size == all.size ? [] : after
  end

  # The line a number wears on the first paint: bars for one drawn in bars;
  # else its place among the numbers drawn in lines while the chart
  # compares them, else solid.
  def chart_line(view, key)
    return BARS if Progress::Numbers::BARS.include?(key)

    view[:chart][:indexed] ? (view[:drawn] - Progress::Numbers::BARS).index(key).to_i : 0
  end

  # A link's address as a GET form asks for it: its path, and its params as
  # [name, value] pairs for hidden fields, since the form sends only its own.
  def chart_form_target(url)
    path, query = url.split("#").first.split("?", 2)
    [ path, URI.decode_www_form(query.to_s) ]
  end

  # The colour of a change's arrow; only the arrow wears it.
  def chart_tone(up)
    { true => "text-up", false => "text-down" }[up]
  end
end
