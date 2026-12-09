module ShareCards
  # What the card a shared link shows draws for a builder's page, or for one of
  # their projects: the page's own cards (Progress::GatherService, or
  # FocusService for a project) and the builder's avatar (AvatarService).
  class GatherService < ApplicationService
    # slug: a project's name, as in its page's URL; none for the builder's card.
    attr_accessor :user, :slug
    # cards: the builder's, in the page's order, or the project's alone.
    # avatar: image bytes; nil when GitHub gives none, and the card shows initials.
    attr_reader :cards, :avatar

    validates :user, presence: true

    private

    def execute
      page = slug ? Progress::FocusService.new(user: user, slug: slug) : Progress::GatherService.new(user: user)
      page.call
      return unless absorb_errors(page)

      @cards = slug ? [ page.card ] : page.cards
      avatar = AvatarService.new(user: user)
      avatar.call
      @avatar = avatar.avatar
    end
  end
end
