# A post Openstage drafted for a builder about one of their projects, when
# they asked: the model's post, or its own sentence when it declined (kept for
# /admin, never shown to the builder), or nothing when the call failed. It
# keeps what it read and the tokens it took; once posted, its entry.
class PostDraft < ApplicationRecord
  # A builder's drafts a day: three on Free, ten on Pro, for now (Pedro's word,
  # 2026-12-02, to measure whether builders want them). Nothing shows the
  # number until it is reached. A draft that did not arrive does not count.
  DAILY = { free: 3, pro: 10 }.freeze
  # Open to every builder (Pedro's word, 2026-12-10, after the drafts were
  # rebuilt and tried live on his account), and the landing and llms.txt
  # carry their words. Shut, they are the owner's alone.
  OPEN = true
  # How long Openstage looks for a draft on X after Post to X (FindOnXJob).
  ON_X = 15.minutes

  belongs_to :user
  belongs_to :github_repo
  belongs_to :entry, optional: true
  # What the builder picked to post about; none on a draft from before picking.
  belongs_to :post_draft_grouping, optional: true

  enum :status, { drafted: "drafted", declined: "declined", failed: "failed" }, validate: true

  validates :period_start, :period_end, :commits_count, presence: true

  def self.open_to?(user)
    OPEN || user&.owner? || false
  end

  # The owner's drafts have no end (Pedro's word, 2026-12-09).
  def self.daily_for(user)
    return Float::INFINITY if user.owner?

    DAILY.fetch(user.pro? ? :pro : :free)
  end

  # What the model answered, a draft or a decline: the drafts a day counts.
  scope :answered, -> { where(status: %i[drafted declined]) }

  def posted?
    entry_id.present?
  end

  # Sent to X with Post to X, and looked for there still.
  def waiting_on_x?
    x_sent_at.present? && !posted? && x_sent_at > ON_X.ago
  end

  # Sent to X, and not found there in the time it was looked for.
  def missed_on_x?
    x_sent_at.present? && !posted? && x_sent_at <= ON_X.ago
  end
end
