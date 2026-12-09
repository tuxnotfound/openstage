class SyncLog < ApplicationRecord
  belongs_to :user

  enum :source, { github: "github", twitter: "twitter" }
  enum :status, { running: "running", success: "success", failed: "failed" }

  # The longest a sync runs, as GithubSyncJob's lock holds it. A log still
  # running past it belongs to a run that died (User::Syncs).
  LONGEST_RUN = 30.minutes

  # GithubSyncJob's note when GitHub turns down the builder's token. The
  # dashboard then offers to reconnect instead of syncing.
  TOKEN_REJECTED = "GitHub no longer accepts Openstage's access to your account. Reconnect GitHub to resume syncing.".freeze

  validates :source, presence: true
  validates :status, presence: true
  validates :ran_at, presence: true

  def token_rejected?
    failed? && error_message == TOKEN_REJECTED
  end
end
