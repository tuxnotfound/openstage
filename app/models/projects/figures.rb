module Projects
  # One number for each of a builder's projects, as the dashboard's list
  # writes it in its column and sorts by it: commits, stars, downloads and
  # site visits all time, and MRR on the last day Stripe was read, in one
  # currency, since MRR is a month's rate and never adds up over time. Each
  # is read only when asked for. On Free, site visits and MRR count for the
  # one project Free counts them for (SiteVisits::Slot, Revenue::Slot), as
  # the dashboard's lines say.
  class Figures
    KEYS = %w[commits stars downloads visits mrr].freeze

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

    # The numbers at least one of the projects has.
    def kept
      KEYS.select { |key| of(key).values.any?(&:positive?) }
    end

    # The currency MRR is written in; nil before it is read, or with none.
    def currency
      @levels&.currency
    end

    private

    def read(key)
      case key
      when "commits" then commits
      when "stars" then @repos.to_h { |repo| [ repo.id, repo.fact_count("stars") ] }
      when "downloads" then downloads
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

    # npm's, the one place downloads come from so far.
    def downloads
      NpmDownloadDay.where(github_repo_id: @repos.select(&:npm_package).map(&:id)).group(:github_repo_id).sum(:downloads)
    end

    def visits
      slot = SiteVisits::Slot.new(@user)
      SiteVisitDay.where(github_repo_id: @repos.reject { |repo| slot.instead_of(repo) }.map(&:id)).group(:github_repo_id).sum(:visits)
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
