class GithubRepo
  # Its stars and npm downloads as its card and page show them
  # (Projects::Facts), and its own X account.
  module Facts
    extend ActiveSupport::Concern

    # A name as npm takes it, with or without a scope; npm's oldest packages
    # keep capitals, so case is not checked.
    NPM_PACKAGE = %r{\A(?:@[a-z0-9][a-z0-9._~-]*/)?[a-z0-9][a-z0-9._~-]*\z}i

    included do
      has_many :npm_download_days, dependent: :delete_all

      normalizes :x_username, with: ->(value) { value.strip.sub(User::Contacts::X_PREFIX, "").presence }
      validates :x_username, format: { with: User::Contacts::X_USERNAME, message: "takes letters, numbers and underscores, up to 15" },
                             allow_blank: true
      validates :npm_package, format: { with: NPM_PACKAGE }, length: { maximum: 214 }, allow_nil: true
    end

    # Its count of a fact: its stars now, or its package's downloads over the
    # last week npm counted.
    def fact_count(key)
      case key
      when "stars" then stars_count.to_i
      when "downloads" then npm_package ? npm_week_downloads.to_i : 0
      else 0
      end
    end

    # What its visitors see of a fact: its count while above zero and its
    # builder shows it; nil otherwise.
    def public_fact(key)
      count = fact_count(key)
      count if count.positive? && picks?(key)
    end

    # Whether an npm package's repository, as npm writes it, is this repo:
    # "git+https://github.com/owner/repo.git", "git@github.com:owner/repo",
    # "github:owner/repo" or "owner/repo", a folder after it allowed.
    def npm_source?(repository)
      path = repository.to_s.strip.delete_prefix("git+").sub(%r{\A(?:github:|(?:(?:https?|git|ssh)://)?(?:git@)?(?:www\.)?github\.com[/:])}i, "")
      return false if path.match?(%r{\A[a-z]+:}i)

      path.split("/").first(2).join("/").delete_suffix(".git").casecmp?(full_name)
    end

    # The X account its page links: its own, else its builder's while their
    # stage shows theirs.
    def page_x_username
      x_username.presence || user.public_x_username
    end
  end
end
