# Post to X's answer, once what the box holds is kept for X
# (XSends::SendService): X's compose box with it. The first time, when
# Openstage has not read the builder's X account, X's page that asks them
# to let it comes first, and XAccountsController#callback goes on from there.
module PostsToX
  extend ActiveSupport::Concern

  private

  def go_to_x(x_send)
    return redirect_to(helpers.x_compose_url(x_send.text), allow_other_host: true, status: :see_other) if current_user.x_connected?

    verifier = SecureRandom.urlsafe_base64(48)
    session[:x_connect] = { "state" => SecureRandom.hex(16), "verifier" => verifier, "x_send_id" => x_send.id }
    redirect_to XGateway.authorize_url(redirect_uri: callback_x_account_url, state: session[:x_connect]["state"], verifier: verifier),
                allow_other_host: true, status: :see_other
  end
end
