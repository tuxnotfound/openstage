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
      # The page is the product. A new builder lands on their own profile and
      # watches it fill, not on a dashboard of controls, unless the button
      # they signed up with named a page (SignIns::KeepReturnService).
      if (page = session.delete(:return_to))
        redirect_to page, notice: "Welcome to Openstage, #{user.display_name}!"
      else
        redirect_to profile_path(user.username), notice: "Welcome to Openstage, #{user.display_name}! This is your stage."
      end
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
