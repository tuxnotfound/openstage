# The dashboard's tour reports its steps here from its script (Tours::STEPS),
# which needs no answer. Its last report goes out as the builder's click
# leaves the page for Set up site visits.
class DashboardToursController < ApplicationController
  before_action :require_authentication

  def update
    service = Tours::RecordService.new(user: current_user, step: params[:step].to_s)
    head(service.call ? :no_content : :unprocessable_content)
  end
end
