module Projects
  # The npm package whose downloads a project shows, named or cleared on its
  # own view (Projects::SetPackageService). A refusal says why.
  class PackagesController < ApplicationController
    before_action :require_authentication

    def update
      repo = current_user.github_repos.find(params[:project_id])
      service = SetPackageService.new(repo: repo, name: params[:package].to_s)
      saved = service.call
      redirect_to edit_project_path(repo, anchor: "downloads"), status: :see_other,
                  notice: ("#{repo.name} saved." if saved), alert: (service.errors.full_messages.to_sentence unless saved)
    end
  end
end
