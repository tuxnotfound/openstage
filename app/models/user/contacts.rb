class User
  # A builder's email and X account, and whether their page shows each. Both
  # stay hidden until the builder turns them on. The email is also where the
  # builder's own mail goes. The X account is connected once the builder let
  # Openstage read it on X's page, for Post to X (XSends::ConnectService); an
  # X username typed by hand after it is the builder's word, not X's, so the
  # account is no longer connected.
  module Contacts
    extend ActiveSupport::Concern

    # How people paste an X account: "@name", "x.com/name" or the whole link.
    X_PREFIX = %r{\A(?:https?://)?(?:www\.)?(?:x|twitter)\.com/|\A@}i
    # X's own rule for a username, which GitHub's profile keeps too.
    X_USERNAME = /\A[A-Za-z0-9_]{1,15}\z/

    included do
      normalizes :email, with: ->(value) { value.strip.presence }
      normalizes :x_username, with: ->(value) { value.strip.sub(X_PREFIX, "").presence }

      validates :email, format: { with: URI::MailTo::EMAIL_REGEXP, message: "is not an email address" }, allow_blank: true
      validates :x_username, format: { with: X_USERNAME, message: "takes letters, numbers and underscores, up to 15" },
                             allow_blank: true
      before_save :forget_x_account, if: :x_username_typed?
    end

    class_methods do
      # The X account a GitHub profile names, for Post to X, which looks for
      # the post there; nil when it names none. Kept hidden like one typed in
      # Settings.
      def x_username_on_github(auth)
        name = auth.dig("extra", "raw_info", "twitter_username").to_s
        name if name.match?(X_USERNAME)
      end
    end

    # What the builder's page shows: nil unless they chose to show it.
    def public_email
      email if show_email?
    end

    def public_x_username
      x_username if show_x_username?
    end

    def x_connected?
      x_user_id.present?
    end

    private

    # A new X username with no word from X in the same save.
    def x_username_typed?
      will_save_change_to_x_username? && !will_save_change_to_x_user_id? && !will_save_change_to_x_connected_at?
    end

    def forget_x_account
      self.x_user_id = nil
      self.x_connected_at = nil
    end
  end
end
