module PostDrafts
  # Asks the model for a post about one of a builder's projects, from the
  # commits a stranger sees in the period the dashboard offers, and keeps what
  # came back: a draft, a decline with the model's sentence, or a failure.
  # It refuses with no call when there is no key, when the project is not the
  # builder's or not offered now, or when the day's drafts are used.
  class WriteService < ApplicationService
    PROMPT = Rails.root.join("config/prompts/post_draft.md")
    DECLINE = /\ANO_POST\b[\s:.-]*/
    FAILED = "The draft did not arrive. Try again in a minute.".freeze
    NUMBERS = { 3 => "three", 10 => "ten" }.freeze

    attr_accessor :user, :repo
    attr_reader :draft

    validates :user, :repo, presence: true
    validate :key_present, :repo_of_the_builder
    validate :offered_now, :drafts_left, if: -> { errors.none? }

    private

    def execute
      record = Record.new(user, offer.row_for(repo))
      reply = AnthropicGateway.reply(system: PROMPT.read, text: record.text)
      keep(record, **answer(reply[:text]), input_tokens: reply[:input_tokens], output_tokens: reply[:output_tokens])
    rescue ApplicationGateway::Error => error
      Rails.error.report(error, handled: true, context: { user_id: user.id, github_repo_id: repo.id })
      keep(record, status: :failed)
      errors.add(:base, FAILED)
    end

    def key_present
      errors.add(:base, FAILED) unless AnthropicGateway.configured?
    end

    def repo_of_the_builder
      errors.add(:base, "No such project.") unless repo.nil? || repo.user_id == user&.id
    end

    def offered_now
      errors.add(:base, "No draft for #{repo.name}. It has fewer than #{Offer::LEAST} new commits.") unless offer.row_for(repo)
    end

    # The day's number shows only here, once it is reached.
    def drafts_left
      daily = PostDraft.daily_for(user)
      errors.add(:base, "You have used today's #{NUMBERS.fetch(daily, daily.to_s)} drafts.") unless offer.drafts_left.positive?
    end

    def offer
      @offer ||= Offer.new(user)
    end

    # A decline keeps the model's sentence for /admin; the builder never sees it.
    def answer(text)
      return { status: :drafted, text: text } unless text.match?(DECLINE)

      { status: :declined, text: text.sub(DECLINE, "").strip }
    end

    def keep(record, **attributes)
      @draft = user.post_drafts.create!(github_repo: repo, period_start: record.period_start, period_end: record.period_end,
                                        commits_count: record.commits_count, **attributes)
    end
  end
end
