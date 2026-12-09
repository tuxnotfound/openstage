module PostDrafts
  # What each ask behind a draft checks before it calls the model: a key, a
  # project of the builder's offered now, and a draft left today. Grouping a
  # project's commits into features and writing the draft both ask.
  class AskService < ApplicationService
    FAILED = "The draft did not arrive. Try again in a minute.".freeze
    NUMBERS = { 3 => "three", 10 => "ten" }.freeze

    attr_accessor :user, :repo

    validates :user, :repo, presence: true
    validate :key_present, :repo_of_the_builder
    validate :offered_now, :drafts_left, if: -> { errors.none? }

    private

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

    def report(error)
      Rails.error.report(error, handled: true, context: { user_id: user.id, github_repo_id: repo.id })
    end
  end
end
