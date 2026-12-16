# npm's download counts (api.npmjs.org). Public, no key. npm counts a day a
# day or two late, and writes a day it has not counted yet as 0.
class NpmDownloadsGateway < ApplicationGateway
  # Downloads over the last seven days npm counted, as npmjs.com shows them;
  # 0 for a package npm does not know.
  def self.last_week(package)
    get("/downloads/point/last-week/#{package}")[:downloads].to_i
  rescue NotFound
    0
  end

  # Each day's downloads from one day to another, at most 18 months apart,
  # as [{ day:, downloads: }], oldest first; none for a package npm does not
  # know.
  def self.daily(package, from:, to:)
    get("/downloads/range/#{from.iso8601}:#{to.iso8601}/#{package}")[:downloads].to_a.map do |each|
      { day: Date.iso8601(each[:day]), downloads: each[:downloads].to_i }
    end
  rescue NotFound
    []
  end

  def self.base_url
    "https://api.npmjs.org"
  end
  private_class_method :base_url
end
