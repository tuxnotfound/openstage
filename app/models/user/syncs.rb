class User
  # A builder's syncs from GitHub, as the pages that wait on them read them.
  module Syncs
    extend ActiveSupport::Concern

    def last_synced_at(source:)
      sync_logs.where(source: source, status: :success).maximum(:ran_at)
    end

    # True from sign-up until the first GitHub sync has written its log: the
    # year's commits are still on their way (the stage, the recap).
    def awaiting_first_sync?
      github_access_token.present? && sync_logs.where(source: :github).none?
    end
  end
end
