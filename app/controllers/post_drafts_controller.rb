# Asks for a draft of a post about the features the builder picked on one of
# their projects, from Draft an entry's list or a draft's Draft again. A draft
# comes back in the box; a decline or a refusal comes back as a message. Not
# there for a builder it is not open to yet (PostDraft::OPEN).
class PostDraftsController < ApplicationController
  before_action :require_authentication
  before_action -> { head :not_found unless PostDraft.open_to?(current_user) }

  def create
    repo = current_user.github_repos.find(params[:github_repo_id])
    service = PostDrafts::WriteService.new(user: current_user, repo: repo, grouping_id: params[:grouping_id], picked: params[:features])
    return redirect_to(dashboard_path, alert: service.errors.full_messages.to_sentence) unless service.call

    draft = service.draft
    return redirect_to(dashboard_path(draft: draft.id)) if draft.drafted?

    # The model's own sentence can name the builder's commit titles, so a
    # decline is said in fixed words.
    redirect_to dashboard_path, notice: "No draft for #{repo.name}. There was not enough in its #{helpers.pluralize(draft.commits_count, 'commit')} to write one."
  end
end
