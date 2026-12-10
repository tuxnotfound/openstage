class EntriesController < ApplicationController
  include EntriesSection

  before_action :require_authentication
  before_action :set_entry, only: [ :show, :edit, :update, :destroy ]

  # Post entry, from the box. Post to X sends the box to X's compose box
  # first (XSends::SendService), and the box holds it until the post is
  # found there; Post entry from a box holding it closes it (XSends::PostService).
  def create
    return send_to_x if params[:to_x].present?
    return post_held if held_send

    @entry = current_user.entries.build(entry_params)
    @entry.source = :manual

    if @entry.save
      redirect_to dashboard_path, notice: "Entry posted."
    else
      redirect_to dashboard_path, alert: @entry.errors.full_messages.to_sentence
    end
  end

  # The row again, into its frame: the edit form's Cancel.
  def show
    return redirect_to(dashboard_path) unless turbo_frame_request?

    render partial: "dashboard/entry_row", locals: { entry: @entry, list: helpers.entry_list_of(@entry) }
  end

  def edit
    # Rendered inside a Turbo Frame on the dashboard
  end

  # Hide, restore, pin, make private or public, one switch a click; else the
  # edit form's fields, on an entry logged by hand.
  def update
    return switch if Entries::SwitchService::SWITCHES.any? { |key| params.key?(key) }
    return render(:edit, status: :unprocessable_entity) unless @entry.manual? && @entry.update(entry_params)

    answer(notice: "Entry updated.")
  end

  def destroy
    service = Entries::DeleteService.new(entry: @entry)
    service.call ? answer(notice: "Entry deleted.") : answer(alert: service.errors.full_messages.to_sentence)
  end

  private

  def set_entry
    @entry = current_user.entries.find(params[:id])
  end

  def send_to_x
    service = XSends::SendService.new(user: current_user, x_send: held_send, fields: entry_params.to_h, x_username: params[:x_username])
    return redirect_to(dashboard_path, alert: service.errors.full_messages.to_sentence) unless service.call

    redirect_to helpers.x_compose_url(service.x_send.text), allow_other_host: true, status: :see_other
  end

  # The send the box held, when Post to X or Post entry came from it.
  def held_send
    @held_send ||= current_user.x_sends.typed.open.find_by(id: params[:x_send_id]) if params[:x_send_id].present?
  end

  def post_held
    service = XSends::PostService.new(user: current_user, x_send: held_send, fields: entry_params.to_h)
    return redirect_to(dashboard_path, alert: service.errors.full_messages.to_sentence) unless service.call

    redirect_to dashboard_path, notice: "Entry posted."
  end

  def entry_params
    params.require(:entry).permit(:entry_type, :title, :body, :url, :occurred_at, :repo_name)
  end

  def switch
    switches = params.slice(*Entries::SwitchService::SWITCHES).permit(*Entries::SwitchService::SWITCHES)
    service = Entries::SwitchService.new(entry: @entry, user: current_user, **switches.to_h.symbolize_keys)
    service.call ? answer : answer(alert: service.errors.full_messages.to_sentence)
  end

  # With Turbo, the Entries section redraws what the click changed and
  # nothing else, so the page keeps its place; without it, the dashboard
  # comes back on the tab and filters the click came from.
  def answer(notice: nil, alert: nil)
    respond_to do |format|
      format.turbo_stream do
        @from, @alert = entries_tab_key, alert
        changed unless alert
        render "entries/changed"
      end
      format.html { redirect_to dashboard_path(**entries_back_params, anchor: "entries"), notice: notice, alert: alert }
    end
  end

  # Every tab as it is now, and whether the entry is still in the list its
  # row was clicked in.
  def changed
    @entry_tabs = entries_tabs
    @stays = !@entry.destroyed? && @entry_tabs.find { |tab| tab.key == @from }&.includes?(@entry) || false
  end
end
