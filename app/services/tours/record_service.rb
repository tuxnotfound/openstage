module Tours
  # A step of the dashboard's tour as its builder takes it (Tours::STEPS):
  # counted once a day for /admin (Tours::Funnel), and a skip or setup ends
  # the tour, so it never shows again.
  class RecordService < ApplicationService
    attr_accessor :user, :step

    validates :user, presence: true
    validates :step, inclusion: { in: STEPS }

    private

    def execute
      Event.track("tour", user: user, detail: step)
      return unless ENDS.include?(step) && user.tour_ended_at.nil?

      user.update(tour_ended_at: Time.current)
      absorb_errors(user)
    end
  end
end
