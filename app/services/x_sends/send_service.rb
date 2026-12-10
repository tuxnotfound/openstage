module XSends
  # Post to X, from a draft or from an entry typed in the box: keeps the box
  # as it stands and when it was pressed, and starts looking for the post on
  # X (FindOnXJob), which puts the entry on the stage once the post is there.
  # Until then the box keeps it, and Post entry still works. Sent again, from
  # the same draft or the box holding a send (x_send), it starts over. Needs
  # the builder's X username, saved from the ask beside the button when
  # Openstage has none; refuses what Post entry refuses.
  class SendService < ApplicationService
    NO_X_USERNAME = "Add your X username to post to X.".freeze

    attr_accessor :user, :draft, :x_send, :fields, :x_username

    validates :user, :fields, presence: true
    validate :x_username_known, :postable

    private

    def execute
      transaction do
        next unless save_x_username

        self.x_send = draft ? XSend.find_or_initialize_by(post_draft: draft) : x_send || XSend.new
        x_send.update!(user: user, fields: fields, sent_at: Time.current, entry: nil, post_url: nil)
        after_commit { FindOnXJob.set(wait: FindOnXJob::EVERY).perform_later(x_send.id, x_send.sent_at.iso8601(6)) }
      end
    end

    def x_username_known
      errors.add(:base, NO_X_USERNAME) if user && user.x_username.blank? && x_username.blank?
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

    def save_x_username
      return true if x_username.blank? || user.x_username.present?

      user.update(x_username: x_username)
      absorb_errors(user)
    end
  end
end
