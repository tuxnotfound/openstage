# A post Openstage drafted for a builder about one of their projects, when
# they asked: the model's post, or its own sentence when it declined (kept for
# /admin, never shown to the builder), or nothing when the call failed. It
# keeps what it read and the tokens it took; once posted, its entry.
class PostDraft < ApplicationRecord
  # A builder's drafts a day, Free and Pro alike. A draft that did not arrive
  # does not count.
  DAILY = 3

  belongs_to :user
  belongs_to :github_repo
  belongs_to :entry, optional: true

  enum :status, { drafted: "drafted", declined: "declined", failed: "failed" }, validate: true

  validates :period_start, :period_end, :commits_count, presence: true

  # What the model answered, a draft or a decline: the drafts a day counts.
  scope :answered, -> { where(status: %i[drafted declined]) }

  def posted?
    entry_id.present?
  end
end
