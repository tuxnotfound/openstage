# The dashboard's list of projects (Projects::DashboardList), as its
# Projects tab draws it and asks for it again: a row per project with its
# name, its colour while it wears one, and its switch, On your stage, which
# saves where it saves today (GithubReposController), and whether its site
# visits wait to be set up, which the tour's third stop points at (setup);
# past MANY projects, the views with their counts, the page, and the app's
# words for a search that finds nothing. The sorts, each the label of the
# column a click sorts by; the numbers the list has a column for, and each
# row's count of them, none at zero (figures); and whether the coloured rows
# drag into another order (reorder), saved at order.
class DashboardProjectsSerializer < ApplicationSerializer
  include Rails.application.routes.url_helpers
  include ActionView::Helpers::NumberHelper

  VIEW_LABELS = { "pinned" => "Pinned", "all" => "All", "hidden" => "Hidden" }.freeze
  SORT_LABELS = { "pinned" => "Pinned", "name" => "Project", "commits" => "Commits", "stars" => "Stars", "downloads" => "Downloads",
                  "visits" => "Site visits", "mrr" => "MRR" }.freeze

  def initialize(list)
    @list = list
  end

  # views: [] up to MANY projects; range: nil with none found; empty: why,
  # then; connect: where GitHub connects, for a builder with no project yet,
  # as an empty chart asks (ChartFilterHelper#chart_step).
  def attributes
    shown = @list.shown
    none = @list.count("all").zero?
    { many: @list.many?, count: @list.count("all"), view: @list.view, query: @list.query, page: @list.current_page, pages: @list.pages,
      pinned: @list.count("pinned"), views: views, range: (range(shown) if @list.many? && shown.any?),
      sort: @list.sort, sorts: SORT_LABELS.map { |key, label| { key: key, label: label } }, columns: @list.columns,
      reorder: @list.reorder?, order: stage_order_path,
      empty: (none ? "Connect your repos to see your commits here." : (empty if shown.empty?)), connect: (new_github_installation_path if none),
      rows: shown.map { |row| row_of(row) } }
  end

  private

  def views
    return [] unless @list.many?

    Projects::DashboardList::VIEWS.map { |key| { key: key, label: VIEW_LABELS.fetch(key), count: number_with_delimiter(@list.count(key)) } }
  end

  def range(shown)
    first = ((@list.current_page - 1) * Projects::DashboardList::PER_PAGE) + 1
    "#{first}–#{first + shown.size - 1} of #{number_with_delimiter(@list.found.size)}"
  end

  # As the stage's list says it (ProjectListSerializer#empty).
  def empty
    kind = [ ("hidden" if @list.view == "hidden"), ("pinned" if @list.view == "pinned"), "project" ].compact.join(" ")
    @list.query.present? ? %(No #{kind} named "#{@list.query}".) : "No #{kind}."
  end

  def row_of(row)
    repo = row.repo
    @slot ||= SiteVisits::Slot.new(repo.user)
    { id: repo.id, name: repo.name, color_class: @list.color_class(repo), pinned: row.pinned?, stage: repo.included?,
      switch: github_repo_path(repo), setup: Projects::Lines.new(repo, slot: @slot).visits_to_set_up?,
      figures: @list.columns.to_h { |key| [ key, figure_of(row, key) ] } }
  end

  # "1,840", "$420"; nil at none.
  def figure_of(row, key)
    count = @list.figure(row, key)
    return unless count.positive?

    key == "mrr" ? Revenue::Money.write(count, @list.figures.currency) : number_with_delimiter(count)
  end
end
