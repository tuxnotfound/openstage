module ShareCards
  # A builder's GitHub avatar, as image bytes a card carries inline, kept a
  # day. A card is still worth drawing without it, so a failed fetch is
  # reported and the card goes on with initials.
  class AvatarService < ApplicationService
    SIZE = 192

    attr_accessor :user
    # nil when GitHub gives none.
    attr_reader :avatar

    validates :user, presence: true

    private

    def execute
      @avatar = Rails.cache.fetch([ "avatar", user.avatar_url, SIZE ], expires_in: 1.day) do
        AvatarGateway.image(user.avatar_url, size: SIZE)
      end
    rescue ApplicationGateway::Error => error
      Rails.error.report(error, handled: true)
      @avatar = nil
    end
  end
end
