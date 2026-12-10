module PostDrafts
  # Looks among a builder's latest posts on X for the draft they sent there
  # with Post to X: theirs, not a repost, posted after they pressed it, with
  # the draft's words (XMatch). Once found, puts the entry on the stage as
  # Post entry does, from the box as it stood then, linked to the post unless
  # they gave a link of their own. found: whether it did.
  class FindOnXService < ApplicationService
    # X's clock and Openstage's may differ by a little.
    SKEW = 2.minutes

    attr_accessor :draft
    attr_reader :found

    validates :draft, presence: true

    private

    def execute
      return unless draft.waiting_on_x? && draft.user.x_username.present?

      post = FxTwitterGateway.posts(draft.user.x_username).find { |each| sent?(each) }
      @found = false
      put_on_stage(post) if post
    end

    def sent?(post)
      !post.repost && post.author.casecmp?(draft.user.x_username) && post.posted_at >= draft.x_sent_at - SKEW &&
        XMatch.new(sent["post"]).match?(post.text)
    end

    def put_on_stage(post)
      service = PostService.new(user: draft.user, draft: draft, to_x: true, x_post_url: post.url, post: sent["post"], kind: sent["kind"],
                                link: sent["link"].presence || post.url, project: sent["project"], occurred_at: sent["occurred_at"])
      @found = service.call
      absorb_errors(service)
    end

    def sent
      draft.x_sent || {}
    end
  end
end
