class User
  # What Openstage drafted for the builder, the features each draft was
  # picked from, and what Post to X sent to X, from a draft or from an entry
  # typed in the box.
  module Drafts
    extend ActiveSupport::Concern

    included do
      has_many :post_drafts, dependent: :delete_all
      has_many :post_draft_groupings, dependent: :delete_all
      has_many :x_sends, dependent: :delete_all
    end
  end
end
