module PostDrafts
  # Drafted posts in a window, for /admin: who asked, what came back, what was
  # posted, and what the calls took and cost. Then each decline, with the
  # model's own sentence, which the builder never sees.
  class Counts
    # Claude Opus 5.5's list price, dollars a million tokens in and out
    # (Anthropic's pricing page, read 2026-11-27).
    PRICE_IN = 4
    PRICE_OUT = 20

    Decline = Data.define(:project, :sentence, :at)

    def initialize(users, since:)
      @drafts = PostDraft.where(user_id: users.select(:id)).where(created_at: since..)
    end

    def builders
      @drafts.distinct.count(:user_id)
    end

    # Builders who used up a day's drafts, wanting more than the day gives,
    # and the days they did. A day is the builder's own; the number is their
    # plan's now.
    def capped
      capped_days.map(&:first).uniq.size
    end

    def capped_days_count
      capped_days.size
    end

    def drafted
      by_status.fetch("drafted", 0)
    end

    def declined
      by_status.fetch("declined", 0)
    end

    def failed
      by_status.fetch("failed", 0)
    end

    def posted
      @drafts.where.not(entry_id: nil).count
    end

    def posted_to_x
      @drafts.where.not(entry_id: nil).where(shared_on_x: true).count
    end

    def input_tokens
      tokens.first
    end

    def output_tokens
      tokens.last
    end

    def dollars
      (input_tokens * PRICE_IN + output_tokens * PRICE_OUT) / 1_000_000.0
    end

    # The newest first.
    def declines
      @drafts.declined.joins(:github_repo).order(created_at: :desc)
             .pluck("github_repos.full_name", :text, :created_at).map { |project, sentence, at| Decline.new(project:, sentence:, at:) }
    end

    private

    def by_status
      @by_status ||= @drafts.group(:status).count
    end

    def capped_days
      @capped_days ||= begin
        builders = User.where(id: @drafts.select(:user_id)).index_by(&:id)
        days = @drafts.answered.pluck(:user_id, :created_at).group_by { |id, at| [ id, at.in_time_zone(builders[id].zone).to_date ] }
        days.select { |(id, _day), drafts| drafts.size >= PostDraft.daily_for(builders[id]) }.keys
      end
    end

    def tokens
      @tokens ||= @drafts.pick(Arel.sql("COALESCE(SUM(input_tokens), 0)"), Arel.sql("COALESCE(SUM(output_tokens), 0)"))
    end
  end
end
