module PostDrafts
  # Puts a project's commits of the week into features, from a row of Draft
  # an entry's list, and opens the list on them for the builder to pick from.
  # Not there for a builder drafts are not open to yet (PostDraft::OPEN).
  class FeaturesController < ApplicationController
    before_action :require_authentication
    before_action -> { head :not_found unless PostDraft.open_to?(current_user) }

    def create
      repo = current_user.github_repos.find(params[:github_repo_id])
      service = GroupService.new(user: current_user, repo: repo)
      return redirect_to(dashboard_path, alert: service.errors.full_messages.to_sentence) unless service.call

      redirect_to dashboard_path(features: repo.id)
    end
  end
end
