module XSends
  # Puts an entry typed in the box on the builder's stage, from the box as
  # it stood when Post to X sent it there, and closes that send: with Post
  # entry, or once the post is found on X (FindService), with the post's
  # address. Refuses what the entry itself refuses, and a send already
  # closed, also when Post entry and a find on X come at once.
  class PostService < ApplicationService
    # The box's fields, under the entry form's names.
    FIELDS = %i[entry_type title body url repo_name occurred_at].freeze
    POSTED = "This entry is already posted.".freeze

    attr_accessor :user, :x_send, :fields, :post_url
    attr_reader :entry

    validates :user, :x_send, presence: true
    validate :send_of_the_builder, :entry_valid

    private

    def execute
      transaction do
        x_send.lock!
        next errors.add(:base, POSTED) unless x_send.entry_id.nil?

        @entry = user.entries.create(entry_attributes)
        absorb_errors(entry) && x_send.update!(entry: entry, post_url: post_url)
      end
    end

    def send_of_the_builder
      errors.add(:base, "No such entry.") unless x_send.nil? || (x_send.user_id == user&.id && x_send.post_draft_id.nil?)
    end

    def entry_valid
      return if user.nil?

      check = Entry.new(user_id: user.id, **entry_attributes)
      errors.merge!(check.errors) unless check.valid?
    end

    def entry_attributes
      fields.to_h.symbolize_keys.slice(*FIELDS).merge(source: :manual)
    end
  end
end
