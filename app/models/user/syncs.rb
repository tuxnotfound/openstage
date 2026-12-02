class User
  # A builder's syncs from GitHub, as the pages that wait on them read them.
  module Syncs
    extend ActiveSupport::Concern

    def last_synced_at(source:)
      sync_logs.where(source: source, status: :success).maximum(:ran_at)
    end

    # True from sign-up until the first GitHub sync has finished: the year's
    # commits are still on their way (the stage, the dashboard, the recap).
    # A sync logs itself running as it starts and writes its projects one by
    # one, so a page read meanwhile has some of them. A log still running
    # past a sync's longest run belongs to one that died, and the wait ends.
    def awaiting_first_sync?
      github = sync_logs.where(source: :github)
      ended = github.where.not(status: :running).or(github.where(ran_at: ...SyncLog::LONGEST_RUN.ago))
      github_access_token.present? && ended.none?
    end
  end
end
