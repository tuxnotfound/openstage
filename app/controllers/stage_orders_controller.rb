# The order of the projects with a colour on a builder's stage, as they drag
# them on the dashboard's Projects tab (Projects::ReorderService). Answers
# its script in status codes; a refusal says why.
class StageOrdersController < ApplicationController
  before_action :require_authentication

  def update
    service = Projects::ReorderService.new(user: current_user, ids: Array(params[:ids]))
    return head(:no_content) if service.call

    render json: { error: service.errors.full_messages.to_sentence }, status: :unprocessable_content
  end
end
