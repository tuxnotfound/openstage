class UsernamesController < ApplicationController
  before_action :require_pending_user

  def new
    @proposed_username = session[:pending_user]["proposed_username"]
  end

  def create
    pending = session[:pending_user]
    user = User.new(
      github_uid: pending["github_uid"],
      github_username: pending["github_username"],
      github_access_token: pending["github_access_token"],
      github_token_scopes: pending["github_token_scopes"],
      display_name: pending["display_name"],
      avatar_url: pending["avatar_url"],
      email: pending["email"],
      username: params[:username],
      signup_ref: User.normalize_ref(session[:signup_ref])
    )

    if user.save
      session.delete(:pending_user)
      session[:user_id] = user.id
      GithubSyncJob.perform_later(user.id)
      # A new builder lands on the dashboard, where its tour shows them where
      # to post, what goes on their stage and how to count their site's
      # visits (Tours), unless the button they signed up with named a page
      # (SignIns::KeepReturnService). Their stage they saw in its preview.
      redirect_to session.delete(:return_to) || dashboard_path, notice: "Welcome to Openstage, #{user.display_name}!"
    else
      @proposed_username = params[:username]
      flash.now[:alert] = user.errors.full_messages.to_sentence
      render :new, status: :unprocessable_entity
    end
  end

  private

  def require_pending_user
    redirect_to root_path unless session[:pending_user].present?
  end
end
