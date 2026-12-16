module Downloads
  # Finds the npm package of each project a builder's stage shows with work
  # on Openstage, at most once a week, unless its builder named one or
  # cleared it (GithubRepo#npm_typed): the name in its repo's root
  # package.json, when the package is public and npm says it comes from this
  # repo, so no project shows another's downloads. A package found the first
  # time is read at once (ReadDownloadsJob).
  class FindService < ApplicationService
    EVERY = 7.days

    # tokens: a GithubExtras::Tokens for this user.
    attr_accessor :user, :tokens
    attr_reader :found

    validates :user, :tokens, presence: true

    private

    def execute
      @found = []
      due.find_each do |repo|
        look(repo)
      rescue ApplicationGateway::Unauthorized, ApplicationGateway::RateLimited
        break
      rescue ApplicationGateway::Error
        # npm or GitHub is down or refused the read: looked at again next
        # sync, and the rest of the refresh runs.
        next
      end
      after_commit { found.each { |id| ReadDownloadsJob.perform_later(id) } }
    end

    def due
      user.github_repos.included_repos.with_entries.where(npm_typed: false).where("npm_found_at IS NULL OR npm_found_at < ?", EVERY.ago)
    end

    def look(repo)
      package = package_in(repo)
      fresh = package && package != repo.npm_package
      repo.npm_download_days.delete_all unless package == repo.npm_package
      repo.update!(npm_package: package, npm_found_at: Time.current, npm_week_downloads: (repo.npm_week_downloads if package == repo.npm_package))
      @found << repo.id if fresh
    end

    def package_in(repo)
      manifest = GithubGateway.package_manifest(repo.full_name, token: tokens.for(repo))
      name = manifest&.dig(:name)
      return unless name.is_a?(String) && manifest[:private] != true && name.match?(GithubRepo::Facts::NPM_PACKAGE)

      name if repo.npm_source?(NpmRegistryGateway.latest(name)&.dig(:repository))
    end
  end
end
