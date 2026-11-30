source "https://rubygems.org"

ruby "3.4.12"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4"

# The original asset pipeline for Rails [https://github.com/rails/sprockets-rails]
gem "sprockets-rails"

# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"

# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"

# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"

# Bundle the React charts (TypeScript) with esbuild [https://github.com/rails/jsbundling-rails]
gem "jsbundling-rails"

# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"

# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"

# Use Tailwind CSS [https://github.com/rails/tailwindcss-rails]
gem "tailwindcss-rails"

# Use Redis adapter to run Action Cable in production
# gem "redis", ">= 4.0.1"

# Use Kredis to get higher-level data types in Redis [https://github.com/rails/kredis]
# gem "kredis"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# GitHub OAuth
gem "omniauth-github", "~> 2.0"
gem "omniauth-rails_csrf_protection"

# Environment variables
gem "dotenv-rails"

# Background jobs
gem "solid_queue"

# GitHub API
gem "octokit", "~> 7.0"
gem "faraday-retry"

# Signs as the GitHub App that reads private repos (C12)
gem "jwt", "~> 3.1"


# Pagination
gem "kaminari"

# The weekly email's chart and the share cards: SVG to PNG through libvips,
# which the Docker image already installs (with librsvg, for SVG)
gem "ruby-vips"

# Payments
gem "stripe"

# Drafted posts: one call to Claude when a builder asks (AnthropicGateway)
gem "anthropic", "~> 2.14"

# The nightly database dump goes to Cloudflare R2 through its S3 API
gem "aws-sdk-s3", require: false

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
# gem "image_processing", "~> 1.2"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ]

  # Testing
  gem "rspec-rails"
  gem "factory_bot_rails"
  gem "faker"

  # Linting
  gem "rubocop-rails-omakase", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # Deploys to tux-box, the shared box; every app there pins the same version
  gem "kamal", "2.12.0", require: false

  # Add speed badges [https://github.com/MiniProfiler/rack-mini-profiler]
  # gem "rack-mini-profiler"

  # Speed up commands on slow machines / big apps [https://github.com/rails/spring]
  # gem "spring"
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "selenium-webdriver"

  gem "shoulda-matchers"
  gem "simplecov", require: false
  gem "webmock"
end
