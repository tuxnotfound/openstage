# What the landing shows, for HomeController and for a preview that found no
# one, which answers with the landing itself (PreviewsController).
module LandingPage
  extend ActiveSupport::Concern

  private

  # Above the fold, a made-up stage that shows every number Openstage counts
  # (home/_hero); a real one showed commits alone, and builders asked what
  # it was for. Then one recent entry at a time, a sign the product is in
  # use. The whole feed left the landing on 2026-09-29, when it sold a
  # network of a handful of people; one entry at a time shows activity
  # without counting heads.
  def load_landing
    lately = Feed::LatelyService.new
    @lately = lately.call ? lately.entries : []
  end
end
