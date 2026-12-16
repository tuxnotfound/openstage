# One click on a project page's Visit (the project's website), View on
# GitHub or X button. Never the builder's own, never a bot's.
class ProjectClick < ApplicationRecord
  KINDS = %w[visit github x].freeze

  belongs_to :user

  validates :kind, inclusion: { in: KINDS }
end
