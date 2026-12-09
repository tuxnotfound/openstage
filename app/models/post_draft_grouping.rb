# One project's commits of the last seven days, put into features by the
# model, for the builder to pick what a draft is about. Kept, so opening the
# project again costs no call while its commits are the same or fewer.
class PostDraftGrouping < ApplicationRecord
  # A feature's place in the grouping is what a pick names.
  Feature = Data.define(:index, :name, :ids)

  belongs_to :user
  belongs_to :github_repo
  has_many :post_drafts, dependent: :nullify

  # The newest grouping that holds every one of these commits.
  def self.covering(ids)
    where("commit_ids @> ARRAY[?]::bigint[]", ids).order(created_at: :desc, id: :desc).first
  end

  # Its features with the commits still among these; a feature left with
  # none is gone.
  def features_among(ids)
    kept = ids.to_set
    features.each_with_index.filter_map do |feature, index|
      among = feature["ids"].select { |id| kept.include?(id) }
      Feature.new(index: index, name: feature["name"], ids: among) if among.any?
    end
  end
end
