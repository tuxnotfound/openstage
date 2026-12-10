module XSends
  # Looks among a builder's latest posts on X for what they sent there with
  # Post to X: theirs, not a repost, posted after they pressed it, with its
  # words (Match). Once found, puts the entry on the stage as Post entry
  # does, from the box as it stood then, a draft's or one typed, linked to
  # the post unless they gave a link of their own. found: whether it did.
  class FindService < ApplicationService
    # X's clock and Openstage's may differ by a little.
    SKEW = 2.minutes

    attr_accessor :x_send
    attr_reader :found

    validates :x_send, presence: true

    private

    def execute
      return unless x_send.waiting? && x_send.user.x_connected?

      post = FxTwitterGateway.posts(handle).find { |each| sent?(each) }
      @found = false
      put_on_stage(post) if post
    end

    def handle
      x_send.user.x_username
    end

    def sent?(post)
      !post.repost && post.author.casecmp?(handle) && post.posted_at >= x_send.sent_at - SKEW && Match.new(x_send.text).match?(post.text)
    end

    def put_on_stage(post)
      fields = x_send.fields.merge("url" => x_send.fields["url"].presence || post.url)
      service = if x_send.post_draft
        PostDrafts::PostService.new(user: x_send.user, draft: x_send.post_draft, to_x: true, x_post_url: post.url, **fields.symbolize_keys)
      else
        PostService.new(user: x_send.user, x_send: x_send, fields: fields, post_url: post.url)
      end
      @found = service.call
      absorb_errors(service)
    end
  end
end
