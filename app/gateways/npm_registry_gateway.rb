# npm's registry: what a package's latest version says of itself. Public, no
# key.
class NpmRegistryGateway < ApplicationGateway
  # { name:, repository: } of a package's latest version, its repository as
  # npm writes it ("git+https://github.com/owner/repo.git", "github:owner/repo")
  # or nil when it names none; nil when npm has no such package.
  def self.latest(package)
    body = get("/#{package}/latest")
    source = body[:repository]
    { name: body[:name].to_s, repository: source.is_a?(Hash) ? source[:url] : source }
  rescue NotFound
    nil
  end

  def self.base_url
    "https://registry.npmjs.org"
  end
  private_class_method :base_url
end
