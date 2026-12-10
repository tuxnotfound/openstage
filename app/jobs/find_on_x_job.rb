# Looks for what Post to X sent (XSends::FindService) every half minute from
# the click, for as long as XSend::ON_X; the dashboard's box shows it as
# waiting meanwhile. FxTwitter going quiet for a turn is waited out as a
# post not there yet. Sending it again starts its own turns and ends these.
class FindOnXJob < ApplicationJob
  EVERY = 30.seconds

  queue_as :default

  def perform(x_send_id, sent_at)
    x_send = XSend.find_by(id: x_send_id)
    return unless x_send&.waiting? && x_send.sent_at.iso8601(6) == sent_at

    service = XSends::FindService.new(x_send: x_send)
    service.call!
    again(x_send_id, sent_at) unless service.found
  rescue ApplicationGateway::Error
    again(x_send_id, sent_at)
  end

  private

  def again(x_send_id, sent_at)
    self.class.set(wait: EVERY).perform_later(x_send_id, sent_at)
  end
end
