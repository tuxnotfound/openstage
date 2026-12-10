module XSends
  # Post to X, from a draft or from an entry typed in the box: keeps the box
  # as it stands and when it was pressed, and starts looking for the post on
  # X (FindOnXJob), which puts the entry on the stage once the post is there.
  # Until then the box keeps it, and Post entry still works. Sent again, from
  # the same draft or the box holding a send (x_send), it starts over. The
  # builder's X account is read on X's page first, when Openstage has not
  # read it (PostsToX); refuses what Post entry refuses.
  class SendService < ApplicationService
    NOT_SET_UP = "Post to X isn't set up yet.".freeze

    attr_accessor :user, :draft, :x_send, :fields

    validates :user, :fields, presence: true
    validate :x_ready, :postable

    private

    def execute
      transaction do
        self.x_send = draft ? XSend.find_or_initialize_by(post_draft: draft) : x_send || XSend.new
        x_send.update!(user: user, fields: fields, sent_at: Time.current, entry: nil, post_url: nil)
        after_commit { FindOnXJob.set(wait: FindOnXJob::EVERY).perform_later(x_send.id, x_send.sent_at.iso8601(6)) }
      end
    end

    # The account read, or X's page to read it on.
    def x_ready
      errors.add(:base, NOT_SET_UP) unless user.nil? || user.x_connected? || XGateway.configured?
    end

    def postable
      return if user.nil?

      check = if draft
        PostDrafts::PostService.new(user: user, draft: draft, **fields.to_h.symbolize_keys)
      else
        PostService.new(user: user, x_send: x_send || XSend.new(user: user), fields: fields)
      end
      errors.merge!(check.errors) unless check.valid?
    end
  end
end
