# A project's npm downloads, read (Downloads::ReadService). A project whose
# package was cleared since the job was queued reads nothing.
class ReadDownloadsJob < ApplicationJob
  queue_as :default

  # npm's outages and rate limits pass.
  retry_on ApplicationGateway::ServerError, ApplicationGateway::ConnectionFailed, ApplicationGateway::RateLimited,
           wait: :polynomially_longer, attempts: 10

  def perform(repo_id)
    repo = GithubRepo.find_by(id: repo_id)
    Downloads::ReadService.new(repo: repo).call! if repo&.npm_package
  end
end
