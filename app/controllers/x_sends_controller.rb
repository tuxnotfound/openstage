# Clear, on the entry box while it holds an entry sent with Post to X: the
# entry leaves the box, and Openstage stops looking for it on X.
class XSendsController < ApplicationController
  before_action :require_authentication

  def destroy
    current_user.x_sends.typed.open.find(params[:id]).destroy
    redirect_to dashboard_path
  end
end
