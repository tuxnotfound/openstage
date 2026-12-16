require "rails_helper"

RSpec.describe NpmRegistryGateway do
  let(:json) { { "Content-Type" => "application/json" } }

  it "reads the repository a package's latest version names, as npm writes it" do
    stub_request(:get, "https://registry.npmjs.org/@scope/tool/latest")
      .to_return(status: 200, headers: json, body: { name: "@scope/tool", repository: { type: "git", url: "git+https://github.com/me/tool.git" } }.to_json)
    stub_request(:get, "https://registry.npmjs.org/short/latest").to_return(status: 200, headers: json, body: { name: "short", repository: "github:me/short" }.to_json)
    stub_request(:get, "https://registry.npmjs.org/bare/latest").to_return(status: 200, headers: json, body: { name: "bare" }.to_json)

    expect(described_class.latest("@scope/tool")).to eq(name: "@scope/tool", repository: "git+https://github.com/me/tool.git")
    expect(described_class.latest("short")).to eq(name: "short", repository: "github:me/short")
    expect(described_class.latest("bare")).to eq(name: "bare", repository: nil)
  end

  it "says nil for a package npm does not have" do
    stub_request(:get, "https://registry.npmjs.org/none/latest").to_return(status: 404, headers: json, body: "\"Not Found\"")

    expect(described_class.latest("none")).to be_nil
  end
end
