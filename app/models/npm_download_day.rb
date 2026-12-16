# A project's npm downloads on one day, as npm counts them
# (Downloads::ReadService).
class NpmDownloadDay < ApplicationRecord
  belongs_to :github_repo
end
