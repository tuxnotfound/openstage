# What a builder sent to X's compose box with Post to X, from a draft or from
# an entry typed in the box: the box as it stood, under the entry form's
# names (fields), and when. Openstage looks for the post on X for ON_X
# (FindOnXJob). It closes once its entry is on the stage, found on X, with
# the post's address, or posted from the box with Post entry.
class XSend < ApplicationRecord
  ON_X = 15.minutes

  belongs_to :user
  belongs_to :post_draft, optional: true
  belongs_to :entry, optional: true

  validates :sent_at, presence: true

  # Sent from an entry typed in the box, not from a draft.
  scope :typed, -> { where(post_draft_id: nil) }
  scope :open, -> { where(entry_id: nil) }

  # Looked for on X still.
  def waiting?
    entry_id.nil? && sent_at > ON_X.ago
  end

  # Not found on X in the time it was looked for.
  def missed?
    entry_id.nil? && sent_at <= ON_X.ago
  end

  # What went to X's compose box: a draft's post, or a typed entry's line,
  # detail and link.
  def text
    return fields["post"].to_s if post_draft_id

    fields.values_at("title", "body", "url").compact_blank.join("\n\n")
  end
end
