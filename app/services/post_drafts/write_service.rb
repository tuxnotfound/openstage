module PostDrafts
  # Asks the model for a post about the features a builder picked on one of
  # their projects, from the commits a stranger sees, and keeps what came
  # back: a draft, a decline with the model's sentence, or a failure. It
  # refuses with no call as AskService does, and when no feature picked is
  # still in the week. Asked again for the same features, it sends the drafts
  # already written for them, so the next one takes an angle they did not.
  class WriteService < AskService
    PROMPT = Rails.root.join("config/prompts/post_draft.md")
    DECLINE = /\ANO_POST\b[\s:.-]*/
    # The newest drafts sent along: enough for three angles and a spare, and
    # the call stays the same size however often the builder asks again.
    EARLIER = 5

    # picked: the places of the features in the grouping.
    attr_accessor :grouping_id, :picked
    attr_reader :draft

    validate :features_picked, if: -> { errors.none? }

    private

    def execute
      record = Record.new(user, repo, features.map { |feature| [ feature.name, commits.values_at(*feature.ids) ] }, drafts: earlier_drafts)
      reply = AnthropicGateway.reply(system: PROMPT.read, text: record.text)
      keep(record, **answer(reply[:text]), input_tokens: reply[:input_tokens], output_tokens: reply[:output_tokens])
    rescue ApplicationGateway::Error => error
      report(error)
      keep(record, status: :failed)
      errors.add(:base, FAILED)
    end

    def features_picked
      errors.add(:base, "Pick a feature to draft from.") if features.empty?
    end

    # The picked features, with their commits still in the week.
    def features
      @features ||= grouping ? grouping.features_among(commits.keys).select { |feature| picks.include?(feature.index) } : []
    end

    def grouping
      @grouping ||= user.post_draft_groupings.find_by(id: grouping_id, github_repo_id: repo.id) if grouping_id.present?
    end

    def commits
      @commits ||= offer.commits_for(repo).index_by(&:id)
    end

    def picks
      Array(picked).compact_blank.map(&:to_i)
    end

    # The builder's drafts on the same features of the same grouping, posted
    # or not, oldest first; declines and failures have no post to differ from.
    def earlier_drafts
      user.post_drafts.drafted.where(post_draft_grouping: grouping, picked: features.map(&:index))
          .order(created_at: :desc, id: :desc).limit(EARLIER).pluck(:text).reverse
    end

    # A decline keeps the model's sentence for /admin; the builder never sees it.
    def answer(text)
      return { status: :drafted, text: text } unless text.match?(DECLINE)

      { status: :declined, text: text.sub(DECLINE, "").strip }
    end

    def keep(record, **attributes)
      @draft = user.post_drafts.create!(github_repo: repo, post_draft_grouping: grouping, picked: features.map(&:index), commit_ids: record.commits.map(&:id),
                                        period_start: record.period_start, period_end: record.period_end, commits_count: record.commits_count, **attributes)
    end
  end
end
