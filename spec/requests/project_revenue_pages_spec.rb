require "rails_helper"
require "support/revenue_data"

RSpec.describe "MRR on the chart pages", type: :request do
  let(:user) { create(:user, username: "builder", pro: true) }
  let!(:repo) { create(:github_repo, user: user, name: "shipnote", full_name: "builder/shipnote") }
  let(:today) { Time.current.in_time_zone(user.zone).to_date }

  before do
    create(:entry, user: user, repo_name: repo.full_name, occurred_at: 2.days.ago)
    account = user.revenue_accounts.create!(provider: "stripe", api_key: "rk_test_ok", read_at: Time.current, read_through: Time.current.in_time_zone(user.zone).to_date)
    product = account.revenue_products.create!(external_id: "prod_m", name: "Monthly", github_repo: repo)
    revenue_day(product, day: today - 10, currency: "usd", mrr: 210_000, subscriptions: 100)
    revenue_day(product, day: today, currency: "usd", mrr: 421_000, subscriptions: 230)
  end

  # A pill's name, then its name on a phone after a slash where it has one.
  def named(pill)
    names = pill.css("span").map(&:text)
    names.any? ? names.join(" / ") : pill.text.squish
  end

  def view
    get "/api/progress/builder", params: { project: repo.full_name, range: "30d" }
    JSON.parse(response.body)
  end

  def figure
    Nokogiri::HTML(response.body).at_css("[data-revenue]")
  end

  def response_status_of_view
    view
    response.status
  end

  def number(key)
    view["numbers"].find { |each| each["key"] == key }
  end

  it "shows MRR and paying customers on Pro, drawing MRR by default" do
    expect(number("mrr")["value"]).to eq("$4,210")
    expect(number("customers")["value"]).to eq("230")
    expect(view["drawn"]).to include("mrr")
  end

  it "reads MRR out on the builder's page where it stands today, over the commits, a pill for each number" do
    get "/builder"
    page = Nokogiri::HTML(response.body)
    pills = page.css(".os-stage-read [aria-label='Numbers on the chart'] a")

    expect(page.css(".os-stage-read .os-hero-big, .os-stage-read .os-hero-what").map(&:text)).to eq([ "$4,210", "MRR today" ])
    expect(pills.map { |pill| [ named(pill), pill["aria-current"] ] }).to eq([ [ "Commits", nil ], [ "MRR", "true" ], [ "Paying customers / Customers", nil ] ])
    expect(pills.map { |pill| Rack::Utils.parse_query(URI(pill["href"]).query)["show"] }).to eq([ "commits", nil, "commits,customers" ])
    expect(page.css("svg[role='img'] path[data-number]").map { |path| path["data-number"] }.uniq).to eq(%w[commits mrr])
  end

  it "leaves them off on Free, which shows them only on the project's own view" do
    user.update!(pro: false)

    expect(number("mrr")).to be_nil
    expect(number("customers")).to be_nil
  end

  it "hides each one its builder switched off, and the other stays" do
    repo.update!(hidden_numbers: %w[mrr])

    expect(number("mrr")).to be_nil
    expect(number("customers")["value"]).to eq("230")
  end

  it "counts nothing for a project with products before their first read" do
    RevenueDay.delete_all
    RevenueCustomerDay.delete_all

    expect(number("mrr")).to be_nil
  end

  it "takes them off the pages when Stripe refuses the key, past the page's cache" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    expect(number("mrr")["value"]).to eq("$4,210")

    user.revenue_accounts.first.update!(refused_at: Time.current)

    expect(number("mrr")).to be_nil
    get "/builder/shipnote"
    expect(figure).to be_nil
  end

  describe "the project's page" do
    it "says its MRR and paying customers under its description, verified" do
      get "/builder/shipnote"

      expect(figure.at_css(".os-num").text).to eq("$4,210")
      expect(figure.text.squish).to eq("$4,210 MRR · 230 paying customers · Verified with Stripe")
    end

    it "says only paying customers for a builder who hides MRR" do
      repo.update!(hidden_numbers: %w[mrr])

      get "/builder/shipnote"

      expect(figure.text.squish).to eq("230 paying customers · Verified with Stripe")
    end

    it "says one paying customer, as one" do
      RevenueCustomerDay.where(day: today).update_all(customers: 1)
      repo.update!(hidden_numbers: %w[mrr])

      get "/builder/shipnote"

      expect(figure.text.squish).to eq("1 paying customer · Verified with Stripe")
    end

    it "says nothing on Free, nor for a builder who hides both" do
      user.update!(pro: false)
      get "/builder/shipnote"
      expect(figure).to be_nil

      user.update!(pro: true)
      repo.update!(hidden_numbers: %w[mrr customers])
      get "/builder/shipnote"
      expect(figure).to be_nil
    end
  end

  it "lists MRR and paying customers in the dashboard's table, in money, each with its switch" do
    sign_in_as(user)

    get "/api/progress/builder", params: { range: "30d", dashboard: 1 }

    cells = JSON.parse(response.body).dig("table", "rows").first["cells"].to_h { |cell| [ cell["key"], cell ] }
    expect(cells["mrr"]).to include("value" => "$4,210", "pick" => true)
    expect(cells["customers"]).to include("value" => "230", "pick" => true)
  end

  it "keeps them off the dashboard on Free too, whose one project shows them on its own view" do
    user.update!(pro: false)
    sign_in_as(user)

    get "/api/progress/builder", params: { range: "30d", dashboard: 1 }

    expect(JSON.parse(response.body).dig("table", "columns").map { |column| column["key"] }).not_to include("mrr", "customers")
  end

  describe "a project whose revenue ended" do
    before do
      RevenueDay.delete_all
      RevenueCustomerDay.delete_all
      revenue_day(RevenueProduct.find_by!(external_id: "prod_m"), day: today - 20, currency: "eur", mrr: 90_000, subscriptions: 9)
    end

    it "shows visitors neither, even over a window where it stood above zero, nor its line under the description" do
      expect(view["numbers"].pluck("key")).to eq([ "commits" ])
      expect(response.body).not_to include('"mrr"', '"customers"')

      get "/builder/shipnote"
      expect(figure).to be_nil
      expect(response.body).not_to include("Verified with Stripe")
    end

    it "lists both at nothing on the dashboard, in its last currency, each with its switch" do
      sign_in_as(user)

      get "/api/progress/builder", params: { range: "30d", dashboard: 1 }

      cells = JSON.parse(response.body).dig("table", "rows").first["cells"].to_h { |cell| [ cell["key"], cell ] }
      expect(cells["mrr"]).to include("value" => "€0", "pick" => true)
      expect(cells["customers"]).to include("value" => "0", "pick" => true)
    end
  end

  describe "a project that has never sold, as the read writes it" do
    let(:product) { RevenueProduct.find_by!(external_id: "prod_m") }

    before do
      RevenueDay.delete_all
      RevenueCustomerDay.delete_all
      revenue_day(product, day: today - 3, currency: "eur", mrr: 0, subscriptions: 0)
    end

    it "shows visitors no MRR and no paying customers: no line under the description, no chip, nothing of them in the JSON" do
      expect(view["numbers"].pluck("key")).to eq([ "commits" ])
      expect(view["drawn"]).to eq([ "commits" ])
      expect(response.body).not_to include('"mrr"', '"customers"')

      get "/builder/shipnote"
      expect(figure).to be_nil
      expect(response.body).not_to include("Verified with Stripe")
      page = Nokogiri::HTML(response.body)
      expect(page.css("[aria-label='Numbers on the chart']")).to be_empty
      expect(page.css(".os-stage-read .os-hero-big, .os-stage-read .os-hero-what").map(&:text)).to eq([ "1", "commit, last 30 days" ])
    end

    it "shows them again after its first sale" do
      revenue_day(product, day: today, currency: "eur", mrr: 1_900, subscriptions: 1)

      expect(number("mrr")["value"]).to eq("€19")
      expect(number("customers")["value"]).to eq("1")

      get "/builder/shipnote"
      expect(figure.text.squish).to eq("€19 MRR · 1 paying customer · Verified with Stripe")
    end

    it "shows paying customers alone while MRR rounds to nothing" do
      revenue_day(product, day: today, currency: "eur", mrr: 40, subscriptions: 1)

      expect(view["numbers"].pluck("key")).to eq(%w[commits customers])

      get "/builder/shipnote"
      expect(figure.text.squish).to eq("1 paying customer · Verified with Stripe")
    end

    it "keeps it off the builder's stage too" do
      get "/api/progress/builder", params: { range: "30d" }

      expect(JSON.parse(response.body)["numbers"].pluck("key")).to eq([ "commits" ])
    end

    it "lists both at nothing on the dashboard, each with its switch, and on analytics" do
      sign_in_as(user)

      get "/api/progress/builder", params: { range: "30d", dashboard: 1 }
      body = JSON.parse(response.body)
      cells = body.dig("table", "rows").first["cells"].to_h { |cell| [ cell["key"], cell ] }
      expect(cells["mrr"]).to include("value" => "€0", "pick" => true)
      expect(cells["customers"]).to include("value" => "0", "pick" => true)
      expect(body["numbers"].pluck("key")).to include("mrr", "customers")
      expect(body.dig("chart", "note")).to eq("No MRR in the last 30 days.")

      get "/analytics"
      expect(response).to have_http_status(:ok)
    end
  end

  it "takes them off the pages once reads have failed for days, past the page's cache" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    expect(number("mrr")["value"]).to eq("$4,210")

    travel_to RevenueAccount::READ_LASTS.from_now + 1.minute

    expect(number("mrr")).to be_nil
    get "/builder/shipnote"
    expect(figure).to be_nil
  end

  it "shows a new read at once, past the page's cache" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    expect(number("mrr")["value"]).to eq("$4,210")

    RevenueDay.where(day: today).update_all(mrr: 500_000)
    user.revenue_accounts.first.update!(read_at: 1.minute.from_now)

    expect(number("mrr")["value"]).to eq("$5,000")
  end
end
