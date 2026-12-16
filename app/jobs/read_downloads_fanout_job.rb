# One job per project with an npm package, so one failure reads every other.
# A builder deleted these 30 days is not read: nothing shows their projects.
class ReadDownloadsFanoutJob < ApplicationJob
  queue_as :default

  def perform
    GithubRepo.where.not(npm_package: nil).joins(:user).merge(User.active).find_each do |repo|
      ReadDownloadsJob.set(priority: 10).perform_later(repo.id)
    end
  end
end
