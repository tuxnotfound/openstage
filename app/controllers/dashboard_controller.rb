class DashboardController < ApplicationController
  include EntriesSection

  before_action :require_authentication

  # The untagged entries the tag line counts: the last 12 months.
  UNTAGGED_RANGE = "12m".freeze
  # The page's two tabs, the first the one it opens on.
  TABS = %w[projects entries].freeze

  # The entry box, then two tabs: Projects, whose script draws the list and
  # brings a project's numbers in (?project= opens them, ?row= lands on a
  # row), and Entries, paginated and searchable (EntriesSection). The tab is
  # in the address (?tab=), so a reload keeps it.
  def index
    respond_to do |format|
      format.html do
        render_frame
        load_page unless performed?
      end
      # Only "Load more" (which always carries before) wants the append stream.
      # Every Turbo form that redirects here (Sync now, entry create) also
      # arrives accepting turbo_stream, because fetch keeps the Accept header
      # across the redirect. Serving them the stream skipped the layout, so the
      # flash only appeared on the next full load and page 1 was appended again.
      format.turbo_stream { @entries_page = entries_tab(entries_tab_key || "news", after: entries_cursor) } if params[:before].present?
    end
  end

  private

  # A frame a click redraws alone, without the rest of the page: the
  # entries' lists as the filters change, or the tag panel as a row is
  # tagged.
  def render_frame
    case (turbo_frame_request_id if turbo_frame_request?)
    when "entries-lists" then render(partial: "dashboard/entry_lists", locals: { tabs: load_entry_tabs })
    when "untagged" then render partial: "dashboard/untagged", locals: { **untagged, back: { tab: "entries" } }
    when "draft-menu-shut", "draft-menu-open" then render_draft_menu(turbo_frame_request_id)
    end
  end

  # Draft an entry's list alone: the projects, or the features of the one
  # ?features= names; a refusal from the ask before it shows over the projects.
  def render_draft_menu(frame)
    load_drafts
    return head(:not_found) unless @draft_offer

    render partial: "dashboard/draft_menu", locals: { offer: @draft_offer, pick: @draft_pick, frame: frame, alert: flash[:alert] }
  end

  # The entries of the last 12 months with no project: counted alone while
  # the panel is closed, and read with the section's tally, which gives each
  # row its tag choices, while it is open.
  def untagged
    window = Progress::Window.new(range: UNTAGGED_RANGE, today: Time.current.in_time_zone(current_user.zone).to_date, first_activity: nil)
    count = current_user.entries.listed_on_page.highlights.untagged.where(occurred_at: window.span.first.in_time_zone(current_user.zone)..).count
    { count: count, labels: window.labels, section: (untagged_section(window) if params[:tag] == "1") }
  end

  def untagged_section(window)
    service = Progress::ComposeService.new(user: current_user, range: window.range, rolling: true)
    service.section if service.call
  end

  def load_page
    @tab = params[:tab].presence_in(TABS) || TABS.first
    load_entry_tabs
    load_sync
    load_tour
    load_week
    load_drafts
    load_held_send
    load_open_project
    @untagged = untagged
    @show_pro_activated = params[:pro] == "activated" && current_user.pro?
  end

  # Without JavaScript, Load more opens the list it came from past its last
  # row; a mark on a chart opens the list on its entry.
  def load_entry_tabs
    @entry_tabs = EntriesSection::TABS.map { |key| entries_tab(key, after: (entries_cursor if key == entries_tab_key)) }
  end

  def load_sync
    @syncing = current_user.awaiting_first_sync?
    @last_github_sync = current_user.last_synced_at(source: :github)
    @sync_logs = current_user.sync_logs.order(ran_at: :desc).limit(5)
  end

  # The tour, until its builder ends it, once the first sync is in and there
  # is a project for it to point at (Tours).
  def load_tour
    return if current_user.tour_ended_at || @syncing || dashboard_projects.count("all").zero?

    @tour = DashboardTourSerializer.new(on: :dashboard).as_json
  end

  # The week's numbers when it has something to say; a quiet week gets a
  # line, never a nag.
  def load_week
    recap = RecapDraft.for_user(current_user)
    @recap_prompt = recap unless recap.quiet?
    @streak = current_user.current_streak
  end

  # Drafted posts, with a key: the draft ?draft= names when it is the
  # builder's and still waits in the box, else the projects a draft can be
  # asked for, and the features of the one ?features= names, once grouped,
  # to pick from in its menu. Any other ?draft= or ?features= is ignored.
  def load_drafts
    return unless AnthropicGateway.configured? && PostDraft.open_to?(current_user)

    @draft = current_user.post_drafts.drafted.where(entry_id: nil).includes(:github_repo, :x_send).find_by(id: params[:draft]) if params[:draft].present?
    return if @draft

    @draft_offer = PostDrafts::Offer.new(current_user)
    @draft_pick = draft_pick if params[:features].present? && @draft_offer.drafts_left.positive?
  end

  # The features of the project ?features= names while it is offered and its
  # grouping still holds its week's commits.
  def draft_pick
    row = @draft_offer.rows.find { |offered| offered.repo.id.to_s == params[:features] }
    pick = PostDrafts::Pick.new(current_user, row.repo, @draft_offer) if row
    pick if pick&.grouping
  end

  # An entry typed in the box and sent with Post to X, which the box holds
  # until it is on the stage or cleared; a draft ?draft= names comes first.
  def load_held_send
    @x_send = current_user.x_sends.typed.open.order(:sent_at).last unless @draft
  end

  # The project whose numbers the address opens, read with the page.
  def load_open_project
    repo = current_user.github_repos.find_by(id: params[:project]) if params[:project].present?
    @open_lines = Projects::Lines.new(repo, pins: (dashboard_projects.pinned_names if dashboard_projects.many?)) if repo
  end
end
