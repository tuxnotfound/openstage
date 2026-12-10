require "rails_helper"

# The revamp's components page, and the light and dark rules it is the first
# page to follow.
RSpec.describe "Kit", type: :request do
  def body_tag
    response.body[/<body[^>]*>/]
  end

  it "shows the components with the theme switch" do
    get "/_kit"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("os-panel", "os-btn", "os-pill", "os-switch", "os-chart")
    expect(response.body).to include('data-controller="theme"')
  end

  it "is dark until the visitor picks" do
    get "/_kit"

    expect(body_tag).to include('data-theme="dark"')
    expect(response.body).to include('<meta name="theme-color" content="#0E0F12">')
  end

  it "follows the visitor's pick" do
    cookies[:theme] = "light"

    get "/_kit"

    expect(body_tag).to include('data-theme="light"')
    expect(response.body).to include('<meta name="theme-color" content="#FFFFFF">')
  end

  it "ignores a theme it does not know" do
    cookies[:theme] = "sepia"

    get "/_kit"

    expect(body_tag).to include('data-theme="dark"')
  end

  # Every page is in the new look, so none is pinned to light any more.
  it "lets every page follow the visitor's pick" do
    sign_in_as(create(:user, pro: true))
    cookies[:theme] = "dark"

    get "/analytics"

    expect(body_tag).to include('data-theme="dark"')
    expect(response.body).to include('data-controller="theme"')
  end
end
