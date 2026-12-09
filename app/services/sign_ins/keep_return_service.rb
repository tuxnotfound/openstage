module SignIns
  # Where a sign-in button brings the builder once they are in, named rather
  # than given as an address, so no link can send a sign-in elsewhere:
  # "recap" is the recap's page (recaps/_pitch's button). Kept as the
  # session's return_to, which a member's sign-in follows
  # (SessionsController) and so does a new builder's claim
  # (UsernamesController).
  class KeepReturnService < ApplicationService
    PAGES = { "recap" => :year_card_path }.freeze

    # session: the visitor's, as the sign-in's request phase has it;
    # to: the button's name for the page.
    attr_accessor :session, :to

    private

    def execute
      page = PAGES[to.to_s]
      session[:return_to] = Rails.application.routes.url_helpers.public_send(page) if page
    end
  end
end
