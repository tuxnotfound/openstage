# X's page sends the builder back here once they let Openstage read their X
# account, or refused, the first time they pressed Post to X (PostsToX).
# Then on to X's compose box with what they sent, or back to the box with
# why not.
class XAccountsController < ApplicationController
  before_action :require_authentication

  def callback
    sent = session.delete(:x_connect) || {}
    x_send = current_user.x_sends.open.find_by(id: sent["x_send_id"])
    service = XSends::ConnectService.new(user: current_user, code: params[:code], state: params[:state], sent_state: sent["state"],
                                         verifier: sent["verifier"], redirect_uri: callback_x_account_url)
    return redirect_to(box_of(x_send), alert: service.errors.full_messages.to_sentence) unless service.call
    return redirect_to(box_of(x_send)) unless x_send

    redirect_to helpers.x_compose_url(x_send.text), allow_other_host: true, status: :see_other
  end

  private

  def box_of(x_send)
    x_send&.post_draft_id ? dashboard_path(draft: x_send.post_draft_id) : dashboard_path
  end
end
