# The recap page's Download and Post on X buttons go through here, so a
# click is counted before the picture downloads or X opens:
# /dashboard/recap/download and /dashboard/recap/post, with ?theme=dark for
# the dark picture. Each builder's own recap only, once a day per button and
# theme (YearCards::Funnel). The address comes from the builder, never the
# URL.
class YearCardClicksController < ApplicationController
  before_action :require_authentication

  EVENTS = { "download" => "year_card_downloaded", "post" => "year_card_post_clicked" }.freeze

  def show
    theme = ("dark" if params[:theme] == "dark")
    Event.track(EVENTS.fetch(params[:to]), user: current_user, detail: theme || "light")

    if params[:to] == "post"
      redirect_to helpers.year_card_post_url(current_user, theme), allow_other_host: true
    else
      redirect_to picture(theme)
    end
  end

  private

  def picture(theme)
    year = YearCards::Year.shown_on(Time.current.in_time_zone(current_user.zone).to_date)
    og_year_path(current_user.username, year, theme: theme, v: YearCards::GatherService.stamp(current_user))
  end
end
