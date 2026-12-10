module PostDrafts
  # Puts a draft on the builder's stage as an entry logged by hand, from the
  # post as it stands in the box: its first sentence is the entry's line and
  # the rest its detail. Ties the draft to the entry, marks whether it went
  # on to X, and closes what Post to X sent from it, with the post's address
  # once found there (XSends::FindService). Refuses a draft that is not the
  # builder's or already posted, also when Post entry and a find on X come
  # at once, and what the entry itself refuses, such as an empty post.
  class PostService < ApplicationService
    # The kinds a builder logs by hand (entries/_type_picker).
    KINDS = %w[milestone shipped note link released].freeze
    # The first sentence ends at a . ! or ? that a space follows.
    FIRST_SENTENCE = /\A(.+?[.!?])\s+(\S.*)\z/m
    POSTED = "This draft is already posted.".freeze

    attr_accessor :user, :draft, :post, :entry_type, :url, :repo_name, :occurred_at, :to_x, :x_post_url
    attr_reader :entry

    validates :user, :draft, presence: true
    validate :draft_of_the_builder, :draft_not_posted, :entry_valid

    private

    def execute
      transaction do
        draft.lock!
        next errors.add(:base, POSTED) if draft.posted?

        @entry = user.entries.create(entry_attributes)
        next unless absorb_errors(entry)

        draft.update!(entry: entry, shared_on_x: to_x.present?)
        draft.x_send&.update!(entry: entry, post_url: x_post_url)
      end
    end

    def draft_of_the_builder
      errors.add(:base, "No such draft.") unless draft.nil? || draft.user_id == user&.id
    end

    def draft_not_posted
      errors.add(:base, POSTED) if draft&.posted?
    end

    def entry_valid
      return if user.nil?

      check = Entry.new(user_id: user.id, **entry_attributes)
      errors.merge!(check.errors) unless check.valid?
    end

    def entry_attributes
      { source: :manual, entry_type: entry_type.presence_in(KINDS) || "shipped", title: line, body: detail, url: url, repo_name: repo_name,
        occurred_at: occurred_at }
    end

    def line
      sentences ? sentences[1] : post.to_s.strip
    end

    def detail
      sentences&.[](2)&.strip
    end

    def sentences
      @sentences ||= post.to_s.strip.match(FIRST_SENTENCE)
    end
  end
end
