module PostDrafts
  # Posts the draft in the entry box as an entry, with Post entry. Post to X,
  # in a tab of its own, goes on to X's compose box with the post in it, and
  # the entry waits until the post is found on X (XSends::SendService); it
  # needs the builder's X username, which the ask beside the button gives
  # when Openstage has none. Not there for a builder drafts are not open to
  # yet (PostDraft::OPEN).
  class EntriesController < ApplicationController
    before_action :require_authentication
    before_action -> { head :not_found unless PostDraft.open_to?(current_user) }

    def create
      draft = current_user.post_drafts.drafted.find(params[:post_draft_id])
      return send_to_x(draft) if params[:to_x].present?

      service = PostService.new(user: current_user, draft: draft, **entry_params)
      return redirect_to(dashboard_path(draft: draft.id), alert: service.errors.full_messages.to_sentence) unless service.call

      redirect_to dashboard_path, notice: "Entry posted."
    end

    private

    def send_to_x(draft)
      service = XSends::SendService.new(user: current_user, draft: draft, fields: entry_params, x_username: params[:x_username])
      return redirect_to(dashboard_path(draft: draft.id), alert: service.errors.full_messages.to_sentence) unless service.call

      redirect_to helpers.x_compose_url(service.x_send.text), allow_other_host: true, status: :see_other
    end

    def entry_params
      params.require(:entry).permit(:entry_type, :post, :url, :repo_name, :occurred_at).to_h.symbolize_keys
    end
  end
end
