# The recap's page for a visitor, from December 1 to January 31
# (YearCards::Year.season?): the demo builder's own recap and the way to make
# yours, GitHub's sign-in. A builder signed in goes to their own. Out of
# season it opens the dashboard, as /recap did since the old recap picker
# went, for its links in weekly emails already sent.
class RecapsController < ApplicationController
  include DemoPage

  def show
    today = Date.current
    return redirect_to dashboard_path unless YearCards::Year.season?(today)
    return redirect_to year_card_path if user_signed_in?

    @user = demo_user or return head :not_found
    @year = YearCards::Year.shown_on(today)
  end
end
