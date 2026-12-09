module PostDrafts
  # Posts the draft in the entry box as an entry, with Post entry; with Post
  # to X, in a tab of its own, the same and then on to X's compose box with
  # the post in it. X reports nothing back, so the message for the tab left
  # behind says how to link the post to the entry. Not there for a builder
  # drafts are not open to yet (PostDraft::OPEN).
  class EntriesController < ApplicationController
    before_action :require_authentication
    before_action -> { head :not_found unless PostDraft.open_to?(current_user) }

    def create
      draft = current_user.post_drafts.drafted.find(params[:post_draft_id])
      service = PostService.new(user: current_user, draft: draft, to_x: params[:to_x].presence, **entry_params)
      return redirect_to(dashboard_path(draft: draft.id), alert: service.errors.full_messages.to_sentence) unless service.call
      return redirect_to(dashboard_path, notice: "Entry posted.") unless service.to_x

      flash[:notice] = "Entry posted. To link your post on X, edit the entry and paste its address."
      redirect_to helpers.x_compose_url(service.post), allow_other_host: true, status: :see_other
    end

    private

    def entry_params
      fields = params.require(:entry).permit(:entry_type, :post, :url, :repo_name, :occurred_at)
      { kind: fields[:entry_type], post: fields[:post], link: fields[:url], project: fields[:repo_name], occurred_at: fields[:occurred_at] }
    end
  end
end
