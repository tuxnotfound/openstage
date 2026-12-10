module PostDrafts
  # Post to X, for a builder whose X username Openstage has: keeps the entry
  # as it stands in the box and when they pressed it, and starts looking for
  # the post on X (FindOnXJob), which puts the entry on the stage once the
  # post is there. Until then the draft stays, and Post entry still works.
  # Saves the X username given beside the button when Settings has none.
  # Refuses what Post entry refuses.
  class SendToXService < ApplicationService
    attr_accessor :user, :draft, :post, :kind, :link, :project, :occurred_at, :x_username

    validates :user, :draft, :post, presence: true
    validate :postable

    private

    def execute
      transaction do
        next unless save_x_username

        draft.update!(x_sent_at: Time.current, x_post_url: nil,
                      x_sent: { post: post, kind: kind, link: link, project: project, occurred_at: occurred_at })
        after_commit { FindOnXJob.set(wait: FindOnXJob::EVERY).perform_later(draft.id, draft.x_sent_at.iso8601(6)) }
      end
    end

    def save_x_username
      return true if x_username.blank? || user.x_username.present?

      user.update(x_username: x_username)
      absorb_errors(user)
    end

    def postable
      entry = PostService.new(user: user, draft: draft)
      errors.merge!(entry.errors) unless entry.valid?
    end
  end
end
