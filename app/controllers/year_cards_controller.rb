# A builder's recap of their year, dark and light, each to download or post
# on X. Every signed-in builder's own since the launch on 2026-12-02; the
# owner opens any builder's with ?username=. The year is the one the recap
# shows today (YearCards::Year.shown_on): this year, or last year in
# January. While a new builder's first sync runs, the page says so and
# refreshes, rather than saying the year earns no recap.
class YearCardsController < ApplicationController
  before_action :require_authentication

  def show
    @user = other_builder || current_user
    @syncing = @user.awaiting_first_sync?
    @year = YearCards::Year.shown_on(Time.current.in_time_zone(@user.zone).to_date)
    @card = YearCards::GatherService.new(user: @user, year: @year)
    @card.call
    @stamp = YearCards::GatherService.stamp(@user)
    @numbers = YearCards::NumbersService.new(user: @user, year: @year).tap(&:call) if @user == current_user && @card.persona
  end

  private

  def other_builder
    User.active.with_username(params[:username]).take! if params[:username].present? && current_user.owner?
  end
end
