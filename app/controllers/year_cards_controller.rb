# A builder's year card, dark and light, each to download or post on X. The
# owner's alone until it launches, as /admin is; the owner opens any
# builder's with ?username=. The year is the one the card shows today
# (YearCards::Year.shown_on): this year, or last year in January.
class YearCardsController < ApplicationController
  before_action :require_owner

  def show
    @user = params[:username].present? ? User.active.with_username(params[:username]).take! : current_user
    @year = YearCards::Year.shown_on(Time.current.in_time_zone(@user.zone).to_date)
    @card = YearCards::GatherService.new(user: @user, year: @year)
    @card.call
  end

  private

  def require_owner
    head :not_found unless current_user&.owner?
  end
end
