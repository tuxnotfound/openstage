module Projects
  # The npm package whose downloads a project shows, named by its builder on
  # its own view, which stops Openstage looking for one (Downloads::FindService);
  # a blank name stops counting. npm must say the package comes from this
  # project's repo, so no project shows another's downloads. A new package
  # is read at once (ReadDownloadsJob).
  class SetPackageService < ApplicationService
    # How a package's npm address is pasted, before its name.
    NPM_ADDRESS = %r{\A(?:https?://)?(?:www\.)?npmjs\.com/package/}i

    attr_accessor :repo, :name

    validates :repo, presence: true
    validate :a_name_npm_takes, if: :package
    validate :from_this_repo, if: -> { repo && package && errors.none? }

    private

    def execute
      changed = package != repo.npm_package
      transaction do
        repo.npm_download_days.delete_all if changed
        repo.update!(npm_package: package, npm_typed: true, npm_week_downloads: (repo.npm_week_downloads unless changed))
        after_commit { ReadDownloadsJob.perform_later(repo.id) } if package && changed
      end
    end

    def package
      name.to_s.strip.sub(NPM_ADDRESS, "").delete_suffix("/").presence
    end

    def a_name_npm_takes
      errors.add(:base, "#{package} is not a name npm takes.") unless package.match?(GithubRepo::Facts::NPM_PACKAGE) && package.size <= 214
    end

    def from_this_repo
      latest = NpmRegistryGateway.latest(package)
      return errors.add(:base, "npm has no package named #{package}.") unless latest
      return errors.add(:base, "npm names no repository for #{package}, so Openstage cannot tell it comes from #{repo.full_name}.") if latest[:repository].blank?

      errors.add(:base, "npm says #{package} comes from #{latest[:repository]}, not #{repo.full_name}.") unless repo.npm_source?(latest[:repository])
    rescue ApplicationGateway::Error
      errors.add(:base, "npm did not answer. Try again in a minute.")
    end
  end
end
