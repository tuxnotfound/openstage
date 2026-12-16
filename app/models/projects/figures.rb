module Projects
  # One number for each of a builder's projects, as the dashboard's list
  # sorts by it and writes it beside each row: commits all time as the
  # builder sees them, stars now, npm downloads over the last week npm
  # counted, site visits over the last 30 days, and MRR on the last day
  # Stripe was read, in one currency. Each is read only when asked for. On
  # Free, site visits and MRR count for the one project Free counts them for
  # (SiteVisits::Slot, Revenue::Slot), as the dashboard's lines say.
  class Figures
    KEYS = %w[commits stars downloads visits mrr].freeze
    VISIT_DAYS = 30

    # repos: the builder's projects to count, shown and hidden.
    def initialize(user, repos)
      @user = user
      @repos = repos
    end

    # { repo id => count }, MRR in its currency's units; a project with none
    # is left out.
    def of(key)
      @of ||= {}
      @of[key] ||= read(key)
    end

    # The currency MRR is written in; nil before it is read, or with none.
    def currency
      @levels&.currency
    end

    private

    def read(key)
      case key
      when "commits" then commits
      when "stars", "downloads" then @repos.to_h { |repo| [ repo.id, repo.fact_count(key) ] }
      when "visits" then visits
      when "mrr" then mrr
      else {}
      end
    end

    def commits
      ids = @repos.to_h { |repo| [ repo.full_name, repo.id ] }
      @user.entries.counted_on_page(reveal: ids.keys).commits.where(repo_name: ids.keys).group(:repo_name).count
           .transform_keys { |name| ids.fetch(name) }
    end

    def visits
      today = Time.current.in_time_zone(@user.zone).to_date
      slot = SiteVisits::Slot.new(@user)
      ids = @repos.reject { |repo| slot.instead_of(repo) }.map(&:id)
      SiteVisitDay.where(github_repo_id: ids, day: (today - (VISIT_DAYS - 1))..today).group(:github_repo_id).sum(:visits)
    end

    def mrr
      book = Revenue::Book.new(@user)
      day = book.read_day
      return {} unless book.live? && day

      slot = Revenue::Slot.new(@user)
      counted = @repos.select { |repo| book.firsts.key?(repo.id) && !slot.instead_of(repo) }
      @levels = book.levels(counted, from: day)
      counted.to_h { |repo| [ repo.id, @levels.mrr(repo.id).fetch(day, 0) ] }
    end
  end
end
