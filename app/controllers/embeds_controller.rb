class EmbedsController < ApplicationController
  skip_forgery_protection only: :show

  def preview
    user = User.active.with_username(params[:username]).take
    return head :not_found unless user

    @script_src = profile_embed_url(user.username)
    @username = user.username
  end

  def show
    user = User.active.with_username(params[:username]).take
    return head :not_found unless user

    track_impression(user)

    latest_entry = user.entries.publicly_listed.without_hidden_commits.chronological.first

    @embed_payload = {
      username: user.username,
      display_name: user.display_name.presence || "@#{user.username}",
      avatar_url: user.avatar_url,
      latest_title: latest_entry&.title,
      latest_type: latest_entry&.entry_type&.humanize,
      latest_url: latest_entry&.url,
      profile_url: profile_url(user.username),
      origin_url: root_url
    }

    expires_in 30.minutes, public: true
    render :show, formats: :js
  end

  private

  def track_impression(user)
    referrer = request.referer.present? ? (URI.parse(request.referer).host rescue nil) : nil
    user.badge_impressions.create!(
      kind:      "embed",
      viewed_at: Time.current,
      referrer:  referrer
    )
  rescue ActiveRecord::ActiveRecordError
    # Don't break embed rendering if impression tracking fails.
  end
end
