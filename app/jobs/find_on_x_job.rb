# Looks for a draft on X (PostDrafts::FindOnXService) every half minute from
# Post to X, for as long as PostDraft::ON_X; the dashboard shows the draft as
# waiting meanwhile. FxTwitter going quiet for a turn is waited out as a post
# not there yet. A second Post to X starts its own turns and ends these.
class FindOnXJob < ApplicationJob
  EVERY = 30.seconds

  queue_as :default

  def perform(draft_id, sent_at)
    draft = PostDraft.find_by(id: draft_id)
    return unless draft&.waiting_on_x? && draft.x_sent_at.iso8601(6) == sent_at

    service = PostDrafts::FindOnXService.new(draft: draft)
    service.call!
    again(draft_id, sent_at) unless service.found
  rescue ApplicationGateway::Error
    again(draft_id, sent_at)
  end

  private

  def again(draft_id, sent_at)
    self.class.set(wait: EVERY).perform_later(draft_id, sent_at)
  end
end
