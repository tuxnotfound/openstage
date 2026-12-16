Rails.application.routes.draw do
  root "home#index"

  # Auth
  get "/auth/github/callback", to: "sessions#create"
  get "/auth/failure", to: "sessions#failure"
  delete "/sign_out", to: "sessions#destroy"

  # Read-only private repos through the Openstage GitHub App (C12). The
  # callback is the App's Setup URL on GitHub.
  get "/github_app/install", to: "github_installations#new", as: :new_github_installation
  get "/github_app/callback", to: "github_installations#create", as: :github_installation_callback

  # Username claim (new user onboarding)
  get "/claim-username", to: "usernames#new", as: :new_username
  post "/claim-username", to: "usernames#create"

  # Dashboard
  get "/dashboard", to: "dashboard#index"
  # A builder's recap of their year, dark and light, to download or post on
  # X (YearCardsController).
  get "/dashboard/recap", to: "year_cards#show", as: :year_card
  # Its Download and Post on X buttons, counted on the way to the picture
  # or to X (YearCardClicksController).
  get "/dashboard/recap/:to", to: "year_card_clicks#show", as: :year_card_click, constraints: { to: /download|post/ }
  # The recap's page for a visitor, in its season (RecapsController).
  get "/recap", to: "recaps#show", as: :recap
  # Set up site visits: a project, its website, the line to paste and its
  # first visit, on one page that every "Set up site visits" leads to.
  resource :site_visits_setup, only: [ :show, :update ], path: "dashboard/site-visits"
  # The dashboard's tour for a new builder: where they are in it, counted
  # for /admin (DashboardToursController).
  resource :dashboard_tour, only: :update, path: "dashboard/tour"

  # Owner-only deploy/migration diagnostics
  get "/_deploy_check", to: "diagnostics#show"

  # The revamp's components in light and dark, to build screens against.
  get "/_kit", to: "kit#show", as: :kit unless Rails.env.production?

  # Owner-only funnel metrics; the gates are scored off this
  get "/admin", to: "admin#show", as: :admin
  post "/admin/test_email", to: "admin#test_email", as: :admin_test_email
  post "/admin/test_weekly_email", to: "admin#test_weekly_email", as: :admin_test_weekly_email

  # The week card and the recap picker are gone; their links in weekly emails
  # already sent open the dashboard (/recap does it out of its season).
  get "/week(/*rest)", to: redirect("/dashboard")

  # Analytics (Pro)
  get "/analytics", to: "analytics#index", as: :analytics

  # What the pages' chart scripts ask for when a view changes, as JSON. "api"
  # is a reserved username, so no builder or project collides with these.
  namespace :api, defaults: { format: :json } do
    get "progress/:username", to: "progress#show", as: :progress, constraints: { username: /[a-zA-Z0-9_-]+/ }
    get "projects/:username", to: "projects#show", as: :projects, constraints: { username: /[a-zA-Z0-9_-]+/ }
    get "analytics", to: "analytics#show", as: :analytics
    # Where a project's site visits stand, as Set up site visits asks while
    # it waits for the first visit.
    get "site_visits/:project_id", to: "site_visits#show", as: :site_visits
    # The dashboard's Projects tab: a view of its list, and one project's
    # numbers, brought in on a click.
    get "dashboard/projects", to: "dashboard_projects#index", as: :dashboard_projects
    get "dashboard/projects/:id", to: "dashboard_projects#show", as: :dashboard_project
  end

  # Sync triggers
  post "/sync/github", to: "syncs#github", as: :sync_github

  # A page view on a project's website, from Openstage's script (public/v.js).
  post "/v", to: "site_visits#create", as: :site_visits
  # A view of a builder's stage or a project's page, sent by the page once it
  # runs in a browser (page_view_controller.js).
  post "/pv", to: "page_views#create", as: :page_views

  # A project as its builder sees it: its words, website and picture, and
  # what counts its site visits.
  resources :projects, only: [ :edit, :update ] do
    resource :site_visits, only: :update, module: :projects
    # The Stripe products whose revenue counts for it.
    resources :revenue_products, only: :update, module: :projects
    # The numbers its visitors see, switched in the dashboard's table and on
    # its own view.
    resource :numbers, only: :update, module: :projects
    # Whether it is pinned to the stage, with a colour, switched in the
    # dashboard's table.
    resource :pin, only: :update, module: :projects
    # The npm package whose downloads it shows, named on its own view.
    resource :package, only: :update, module: :projects
  end

  # The order of the projects with a colour on the stage, dragged on the
  # dashboard's Projects tab.
  resource :stage_order, only: :update

  # A payment provider connected for projects' MRR, on Settings' Integrations tab.
  resources :revenue_accounts, only: [ :create, :destroy ]

  # Repo management. index is the Settings frame that checks GitHub first.
  resources :github_repos, only: [ :index, :update ]

  # Entries
  resources :entries, only: [ :create, :show, :edit, :update, :destroy ] do
    # The progress section's tag panel, for any entry type.
    resource :project, only: :update, module: :entries
  end

  # Drafted posts: one asked for from the entry box, then posted as an entry,
  # to the stage alone or on to X's compose box.
  # A project's commits of the week are first put into features, for the
  # builder to pick what the draft is about.
  namespace :post_drafts do
    resources :features, only: :create
  end
  resources :post_drafts, only: :create do
    resource :entry, only: :create, module: :post_drafts
  end
  # Clear, on the entry box while it holds an entry sent with Post to X.
  resources :x_sends, only: :destroy
  # X's page sends the builder back here after Post to X first reads their X account.
  resource :x_account, only: [] do
    get :callback
  end

  # Checkout / Billing
  post "/checkout", to: "checkouts#create", as: :checkout
  get "/checkout/confirm", to: "checkouts#confirm", as: :checkout_confirm
  get "/billing", to: "checkouts#billing_portal", as: :billing_portal

  # Stripe webhook
  post "/webhooks/stripe", to: "webhooks#stripe", as: :stripe_webhook

  # GitHub App webhooks (C12): installs, uninstalls and repo picks on GitHub
  post "/webhooks/github", to: "github_webhooks#create", as: :github_webhook

  # Email subscribe on public profiles (C11). Token routes sit above the
  # profile catch-all; "subscriptions" is a reserved username.
  post "/:username/subscribe", to: "subscriptions#create", as: :profile_subscribe, constraints: { username: /[a-zA-Z0-9_-]+/ }
  get "/subscriptions/:token/confirm", to: "subscriptions#confirm", as: :confirm_subscription
  # Mail scanners open every link in a mail, so a GET only asks; the POST
  # (the page's button, or a client's RFC 8058 one-click) unsubscribes.
  get "/subscriptions/:token/unsubscribe", to: "subscriptions#confirm_unsubscribe", as: :unsubscribe_subscription
  post "/subscriptions/:token/unsubscribe", to: "subscriptions#unsubscribe"

  # The stop link in the builder's weekly email (F2), same two steps
  get "/weekly_email/unsubscribe", to: "weekly_emails#confirm_unsubscribe", as: :weekly_email_unsubscribe
  post "/weekly_email/unsubscribe", to: "weekly_emails#unsubscribe"

  # Global feed
  get "/feed", to: "feed#index", as: :feed

  # The stage a GitHub user would get, before any sign-in: the landing's form
  # asks /preview?github=. "preview" is a reserved username.
  get "/preview", to: "previews#new", as: :new_preview
  get "/preview/:login", to: "previews#show", as: :preview, constraints: { login: /[a-zA-Z0-9-]+/ }

  # Settings
  get "/settings", to: "settings#show",            as: :settings
  patch "/settings", to: "settings#update"
  patch "/settings/username", to: "settings#update_username", as: :settings_username
  patch "/settings/zone", to: "settings#update_zone", as: :settings_zone
  delete "/settings", to: "settings#destroy"

  # Health check
  get "up" => "rails/health#show", as: :rails_health_check

  # Common scanner targets: return 404 without raising routing exceptions.
  match "/wp-admin/*path", to: ->(_env) { [ 404, { "Content-Type" => "text/plain" }, [ "Not Found" ] ] }, via: :all
  match "/xmlrpc.php", to: ->(_env) { [ 404, { "Content-Type" => "text/plain" }, [ "Not Found" ] ] }, via: :all

  # Some crawlers request favicon.png; avoid hitting profile lookup.
  get "/favicon.png", to: redirect("/favicon.ico", status: 301)

  # Marketing / content pages
  get "/about", to: "pages#about", as: :about
  get "/pricing", to: "pages#pricing", as: :pricing
  get "/privacy", to: "pages#privacy", as: :privacy
  get "/blog", to: "blog#index", as: :blog
  get "/blog/:slug", to: "blog#show", as: :blog_post

  # SEO
  get "/sitemap.xml", to: "sitemaps#show", defaults: { format: :xml }
  # The card a shared link shows. "blog" is a reserved username, so a post's
  # card never meets a builder's.
  get "/og", to: "og_images#site", as: :og_site
  get "/og/blog/:slug", to: "og_images#post", as: :og_post
  get "/og/:username", to: "og_images#builder", as: :og_builder
  get "/og/:username/year/:year", to: "og_images#year", as: :og_year, constraints: { username: /[a-zA-Z0-9_-]+/, year: /\d{4}/ }
  get "/og/:username/:project", to: "og_images#project", as: :og_project, format: false,
      constraints: { username: /[a-zA-Z0-9_-]+/, project: /[a-zA-Z0-9._-]+/ }
  get "/badge/:username", to: "badges#show", as: :profile_badge, defaults: { format: :svg }
  get "/embed/:username/preview", to: "embeds#preview", as: :profile_embed_preview
  get "/embed/:username.js", to: "embeds#show", as: :profile_embed, defaults: { format: :js }
  get "/e/:id/out", to: "entry_clicks#show", as: :entry_click_out

  # GEO — structured summary for LLMs / AI search engines (llmstxt.org)
  get "/llms.txt", to: "llms#show", as: :llms, defaults: { format: :text }

  # A project page's Visit, View on GitHub and X buttons, counted on the way out.
  get "/:username/:project/:to", to: "project_clicks#show", as: :project_click_out, format: false,
      constraints: { username: /[a-zA-Z0-9_-]+/, project: /[a-zA-Z0-9._-]+/, to: /visit|github|x/ }

  # A project's page: the repo's name without its owner. format: false, as
  # repo names may hold a dot. The page is HTML whatever the name ends with:
  # without a format param, Rails ignores a browser's Accept (it holds */*)
  # and reads the format from the path's ending, so a repo named
  # deployment-next.js would render as JavaScript.
  get "/:username/:project", to: "project_pages#show", as: :project_page, format: false,
      defaults: { format: :html }, constraints: { username: /[a-zA-Z0-9_-]+/, project: /[a-zA-Z0-9._-]+/ }

  # Public profiles — must be last
  get "/:username", to: "profiles#show", as: :profile, constraints: { username: /[a-zA-Z0-9_-]+/ }
end
