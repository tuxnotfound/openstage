class ProfilesController < ApplicationController
  include CountsPageViews
  include RefusesFilterCrawls

  def show
    @user = User.active.with_username(params[:username]).take
    unless @user
      return head(:not_found) unless request.format.html?

      @claimed_username = params[:username]
      session[:claimed_username] = @claimed_username
      # A visitor still sees the claim page; search sees no page, so a
      # mistyped or made-up link never becomes one in its index.
      render :claim, status: :not_found
      return
    end

    # The feed never counts a view; the page does, once it runs in a browser.
    @view_ticket = view_ticket(@user) if request.format.html?

    @syncing = syncing?

    @linked = linked_entry

    # Counted as visitors see the page: a project whose builder hides its
    # commits adds none to the entries, nor to the streak below; an entry
    # hidden from the lists still counts. The page is empty only with no
    # public entry at all, as such a project still has its card and its
    # other numbers.
    @total_entries = @user.entries.publicly_counted.without_hidden_commits.count
    @empty = @total_entries.zero? && @user.entries.publicly_counted.none?
    @milestones    = @user.entries.publicly_counted.where(entry_type: :milestone).count
    # public_activity_streak, not current_streak: the latter counts private
    # entries, so the headline number would disclose private working days.
    @streak        = @user.public_activity_streak

    respond_to do |format|
      # In the block, not on request.format: a crawler that asks for */*,
      # as link previews may, gets the page but no html? format.
      format.html { @page, @year_card = gather, year_card_image }
      # The same de-noised public list the page reads, newest 50, no counts.
      format.rss { @rss_entries = @user.entries.publicly_listed.without_tooling_noise.without_hidden_commits.chronological.limit(50) }
    end
  end

  private

  # Only the owner, only until the first sync has written its log. The page
  # polls itself (see the view) so the history appears without a reload.
  def syncing?
    current_user == @user && @user.awaiting_first_sync?
  end

  # A link posted from the recap page (?ref=card) shows that recap, in the
  # theme the builder picked, while their year still earns one: as its
  # preview, and in the recap's season at the top of the page
  # (profiles/page/_recap). Nil otherwise, and the preview is the builder's
  # card. A signed-out person's visit is counted for the builder, once a day
  # (YearCards::Funnel): the closest proof Openstage has that a recap was
  # posted.
  def year_card_image
    return unless params[:ref] == "card"

    count_posted_link_visit
    today = Time.current.in_time_zone(@user.zone).to_date
    year = YearCards::Year.shown_on(today)
    return unless YearCards::GatherService.new(user: @user, year: year).call

    theme = ("dark" if params[:theme] == "dark")
    @posted_recap = { year: year, theme: theme } if YearCards::Year.season?(today)
    og_year_url(@user.username, year, theme: theme)
  end

  def count_posted_link_visit
    return if user_signed_in? || BotDetector.bot?(request.user_agent)

    Event.track("year_card_visit", user: @user, detail: "card")
  end

  # A link to one entry shows it at the top, wherever the page would put it.
  def linked_entry
    @user.entries.publicly_listed.without_hidden_commits.find_by(id: params[:entry]) if params[:entry].present?
  end

  # The page opens on the last 30 days, commits and site visits, every
  # project; ?range=, ?show= and ?projects= pick another view (Progress::Filter),
  # and the projects scope the whole page. ?sort=, ?q=, ?live= and ?page= pick
  # the list of the projects past the cards, as its links do without the script.
  # It counts the projects the stage shows too, a card or a row of its list
  # each, so the header's count matches what a visitor sees: a private
  # repo's project counts, as its card names it; a repo with no work does not.
  def gather
    @projects = 0
    filter = Progress::Filter.from(params)
    service = Progress::GatherService.new(user: @user, range: filter.range, repos: filter.projects, show: filter.show,
                                          listing: Progress::Listing.from(params))
    return unless service.call

    @projects = service.section.tally.projects.all.size
    service
  end
end
