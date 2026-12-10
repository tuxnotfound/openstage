module XSends
  # The builder let Openstage read their X account, on X's own page, the
  # first time they pressed Post to X: Openstage takes the account's id and
  # username from X, so the post it looks for is under the account that
  # posts it, and keeps no token. Refuses an answer that is not the one it
  # sent the builder away for (state), and a refusal on X's page.
  class ConnectService < ApplicationService
    REFUSED = "Your X account wasn't connected.".freeze

    attr_accessor :user, :code, :state, :sent_state, :verifier, :redirect_uri
    attr_reader :account

    validates :user, presence: true
    validate :answer_from_x

    private

    def execute
      @account = XGateway.account(code: code, verifier: verifier, redirect_uri: redirect_uri)
      user.update(x_user_id: account.id, x_username: account.username, x_connected_at: Time.current)
      absorb_errors(user)
    rescue ApplicationGateway::Error => error
      Rails.error.report(error, handled: true)
      errors.add(:base, REFUSED)
    end

    def answer_from_x
      return if code.present? && verifier.present? && sent_state.present? && ActiveSupport::SecurityUtils.secure_compare(state.to_s, sent_state)

      errors.add(:base, REFUSED)
    end
  end
end
