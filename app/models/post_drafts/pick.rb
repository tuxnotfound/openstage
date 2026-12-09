module PostDrafts
  # One project's features of the week for the builder to pick from, the one
  # whose commits reached its page last first, each with its commits and
  # whether drafts already posted said all of them. No grouping when the
  # project's commits changed since it was made: the menu shows the projects.
  class Pick
    Feature = Data.define(:index, :name, :commits, :posted)

    attr_reader :repo, :grouping

    def initialize(user, repo, offer)
      @user = user
      @repo = repo
      @commits = offer.commits_for(repo).to_a
      @grouping = user.post_draft_groupings.where(github_repo: repo).covering(@commits.map(&:id)) if @commits.any?
    end

    def features
      @features ||= grouping ? listed : []
    end

    private

    def listed
      landed = @commits.to_h { |commit| [ commit.id, [ commit.landed_at, commit.id ] ] }
      grouping.features_among(landed.keys).sort_by { |feature| feature.ids.map { |id| landed[id] }.max }.reverse
              .map { |feature| Feature.new(index: feature.index, name: feature.name, commits: feature.ids.size, posted: feature.ids.all? { |id| posted.include?(id) }) }
    end

    def posted
      @posted ||= @user.post_drafts.where(github_repo: repo).where.not(entry_id: nil).where(created_at: Offer::WINDOW.ago..).pluck(:commit_ids).flatten.to_set
    end
  end
end
