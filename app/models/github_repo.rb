class GithubRepo < ApplicationRecord
  # Where a project's site visits can come from; nil counts none.
  SITE_SOURCES = %w[script].freeze

  include Facts

  belongs_to :user
  has_many :subscriptions, dependent: :delete_all
  # The database deletes them with the repo too; dependent makes the
  # association's delete_all delete rather than orphan them.
  has_many :site_visit_days, dependent: :delete_all
  has_many :site_visit_counts, dependent: :delete_all
  has_many :site_visitors, dependent: :delete_all
  # The database leaves them uncounted with the repo gone, as this does.
  has_many :revenue_products, dependent: :nullify
  # The database deletes them with the repo too.
  has_many :post_drafts, dependent: :delete_all
  has_many :post_draft_groupings, dependent: :delete_all

  validates :github_repo_id, presence: true, uniqueness: { scope: :user_id }
  validates :name, presence: true
  validates :full_name, presence: true
  validates :website_edit, :image_edit, length: { maximum: 500 },
                                        format: { with: %r{\Ahttps?://}i, message: "must start with http:// or https://" }, allow_blank: true
  validates :description_edit, length: { maximum: 280 }
  validates :site_source, inclusion: { in: SITE_SOURCES }, allow_nil: true
  validate :hidden_numbers_known

  normalizes :description_edit, :website_edit, :image_edit, with: ->(value) { value.strip.presence }

  scope :included_repos, -> { where(included: true) }
  scope :public_repos, -> { where(private_repo: false) }
  scope :site_script_on, -> { where(site_source: "script") }
  # Every project ever set up for site visits, the first set up first: the
  # one Free counts (SiteVisits::Slot) leads.
  scope :site_set_up_first, -> { where.not(site_set_up_at: nil).order(:site_set_up_at, :id) }
  # Every project ever given a product, the first first: the one Free counts
  # MRR for (Revenue::Slot) leads.
  scope :revenue_set_up_first, -> { where.not(revenue_set_up_at: nil).order(:revenue_set_up_at, :id) }
  # Repos with work on Openstage, shown or hidden: the projects a builder
  # chooses between on the dashboard.
  scope :with_entries, -> {
    where("EXISTS (SELECT 1 FROM entries WHERE entries.user_id = github_repos.user_id AND entries.repo_name = github_repos.full_name)")
  }

  # The repos with these full names, by full name.
  def self.by_full_name(full_names)
    where(full_name: full_names).index_by(&:full_name)
  end

  # The full names of the repos pinned to the stage, in the order they stand
  # there (Progress::Projects).
  def self.pinned_names
    where(pinned: true).order(:pin_position, :full_name).pluck(:full_name)
  end

  # Repos under different owners can share a name, so Settings names the owner
  # of every repo that is not the builder's own.
  def owner_login
    full_name.split("/").first
  end

  def owned_by_user?
    owner_login.casecmp?(user.github_username.to_s)
  end

  # What a project's page says it is: the builder's own words, which win once
  # written; else GitHub's description; else the README's first line.
  def project_description
    description_edit.presence || description.presence || readme_line.presence
  end

  def website
    website_edit.presence || homepage.presence
  end

  def picture
    image_edit.presence || preview_image_url.presence
  end

  # Where a project page's button sends a visitor: "visit", its website;
  # "github", the repo, for public repos only; "x", the X account its page
  # links. nil without one, or for a website that is not http(s), so no
  # button ever opens another scheme.
  def outbound_url(kind)
    case kind
    when "visit" then website if website.to_s.match?(%r{\Ahttps?://\S+\z}i)
    when "github" then "https://github.com/#{full_name}" unless private_repo?
    when "x" then "https://x.com/#{page_x_username}" if page_x_username
    end
  end

  # "Live": the project has a website to visit, the builder's own or GitHub's,
  # the same one its Visit button opens.
  def live?
    outbound_url("visit").present?
  end

  # The host Openstage's script counts on: the website's, the one Live means.
  def site_host
    url = outbound_url("visit")
    URI(url).host&.downcase if url
  rescue URI::InvalidURIError
    nil
  end

  # Whether visits to its website count now: on Pro, every project with its
  # script on; on Free, only the one set up first, while its script is on
  # (SiteVisits::Slot). slot: its builder's, passed in where a list of their
  # projects asks, so the list reads it once.
  def counts_site_visits?(slot: nil)
    (slot || SiteVisits::Slot.new(user)).counts?(self)
  end

  # Its site visits or site visitors, as far as they alone decide whether its
  # page shows them: switched on, counting, and counted at least once.
  def site_number_public?(number, slot: nil)
    picks?(number) && site_first_visit_at.present? && counts_site_visits?(slot: slot)
  end

  # Whether its builder picks a number for visitors to see on its pages:
  # every number is picked until they hide it (Progress::Numbers::PICKABLE,
  # Projects::Facts).
  def picks?(number)
    hidden_numbers.exclude?(number)
  end

  # Whether its builder hides the number one sits beside
  # (Progress::Numbers::Number#beside), which hides it too whatever their
  # pick of it; that pick applies again once the other shows.
  def hides_beside?(number)
    other = Progress::Numbers.find(number)&.beside
    other.present? && !picks?(other)
  end

  # Whether its visitors see a number it counts: one its builder picks and,
  # for site visits and site visitors, one that still counts; and one that
  # sits beside another only while they see that one too
  # (Progress::Numbers.shown).
  def public_number?(number, slot: nil)
    other = Progress::Numbers.find(number)&.beside
    seen = Progress::Numbers::SITE.include?(number) ? site_number_public?(number, slot: slot) : picks?(number)
    seen && (other.nil? || public_number?(other, slot: slot))
  end

  private

  def hidden_numbers_known
    errors.add(:hidden_numbers, "names a number a project cannot hide") unless (Array(hidden_numbers) - Progress::Numbers::PICKABLE - Projects::Facts::KEYS).empty?
  end
end
