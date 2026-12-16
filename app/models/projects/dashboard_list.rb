module Projects
  # The dashboard's list of a builder's projects, as its Projects tab shows
  # it: a row per repo with work on Openstage (GithubRepo.with_entries), each
  # with its rank on the stage, so its colour while it wears one (the pinned
  # ones, Progress::Projects), whether the stage shows it, and a column for
  # each of its numbers (Projects::Figures) that at least one project has.
  # Up to MANY projects, every one is listed. Past it the list opens on the
  # pinned ones; All and Hidden are the other views, PER_PAGE rows a page,
  # and a search narrows the view it is typed in, by name. It opens with the
  # pinned ones first, in the order their stage shows them, and the rest by
  # name; it sorts by name, or by a number, the most first, ties by name, in
  # every view and search, to find a project. A sort never moves the stage.
  # Only with the pinned ones first, every one of them on the page, can the
  # builder drag those into another order (reorder?). row: a project the
  # list opens on, in the view and on the page that hold it.
  class DashboardList
    MANY = ProgressChart::Palette::SIZE
    PER_PAGE = Progress::ListService::PER_PAGE
    VIEWS = %w[pinned all hidden].freeze
    SORTS = [ "pinned", "name", *Figures::KEYS ].freeze

    # pinned: it wears a colour on the stage, as the palette gives the
    # pinned ones (Projects::PinService).
    Row = Data.define(:repo, :rank) do
      def pinned?
        repo.included? && !rank.nil? && ProgressChart::Palette.colored?(rank)
      end
    end

    attr_reader :view, :query, :page, :sort

    def initialize(user, view: nil, query: nil, page: nil, row: nil, sort: nil)
      @user = user
      @query = query.to_s.strip.first(Progress::Listing::QUERY_LENGTH)
      @view = view.to_s.presence_in(VIEWS) || (many? ? "pinned" : "all")
      @sort = sort.to_s.presence_in(SORTS) || "pinned"
      @page = [ page.to_i, 1 ].max
      land_on(row) if row.present?
    end

    def many?
      rows.size > MANY
    end

    def count(view = @view)
      in_view(view).size
    end

    # The rows the search keeps in the view, in the sort's order, before
    # paging.
    def found
      @found ||= sorted(in_view(@view).select { |row| @query.empty? || row.repo.name.downcase.include?(@query.downcase) })
    end

    # Whether the builder can drag the coloured projects into another order:
    # with them first, all of them on the page shown.
    def reorder?
      @sort == "pinned" && @query.empty? && current_page == 1 && (@view == "pinned" || !many?) && pinned_names.size > 1
    end

    # The numbers the list has a column for.
    def columns
      @columns ||= figures.kept
    end

    # A row's count of a number.
    def figure(row, key)
      figures.of(key).fetch(row.repo.id, 0)
    end

    def figures
      @figures ||= Figures.new(@user, rows.map(&:repo))
    end

    def pages
      many? ? [ found.size.fdiv(PER_PAGE).ceil, 1 ].max : 1
    end

    def shown
      return found unless many?

      found.slice((current_page - 1) * PER_PAGE, PER_PAGE) || []
    end

    def current_page
      [ @page, pages ].min
    end

    # A project's row by its repo's full name, nil for none.
    def find(full_name)
      @by_name ||= rows.index_by { |row| row.repo.full_name }
      @by_name[full_name]
    end

    # A project's colour on the stage, nil without one.
    def color_class(repo)
      row = find(repo&.full_name)
      ProgressChart::Palette.project_class(row.rank) if row&.pinned?
    end

    # The stage's projects that wear a colour, by full name.
    def pinned_names
      rows.select(&:pinned?).map { |row| row.repo.full_name }
    end

    private

    def rows
      @rows ||= begin
        repos = @user.github_repos.with_entries.to_a
        ranks = Progress::Projects.new(@user.entries.counted_on_page, pinned: @user.github_repos.pinned_names).all.to_h { [ _1.repo, _1.rank ] }
        stage, hidden = repos.partition(&:included?)
        ordered = stage.sort_by { |repo| [ ranks[repo.full_name] || Float::INFINITY, repo.name.downcase, repo.full_name ] } +
                  hidden.sort_by { |repo| [ repo.name.downcase, repo.full_name ] }
        ordered.map { |repo| Row.new(repo: repo, rank: (ranks[repo.full_name] if repo.included?)) }
      end
    end

    def in_view(view)
      case view
      when "pinned" then rows.select(&:pinned?)
      when "hidden" then rows.reject { |row| row.repo.included? }
      else rows
      end
    end

    def sorted(rows)
      case @sort
      when "pinned" then rows.select(&:pinned?) + alphabetical(rows.reject(&:pinned?))
      when "name" then alphabetical(rows)
      else
        counts = figures.of(@sort)
        rows.sort_by { |row| [ -counts.fetch(row.repo.id, 0), row.repo.name.downcase, row.repo.full_name ] }
      end
    end

    def alphabetical(rows)
      rows.sort_by { |row| [ row.repo.name.downcase, row.repo.full_name ] }
    end

    def land_on(id)
      row = rows.find { |each| each.repo.id.to_s == id.to_s }
      return unless row && many?

      @query = ""
      @view = %w[pinned hidden all].find { |view| in_view(view).include?(row) }
      @page = (sorted(in_view(@view)).index(row) / PER_PAGE) + 1
    end
  end
end
