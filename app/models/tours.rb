# The dashboard's tour, for a builder who has just signed up: six stops,
# the entry box, a project's switch for the stage, the pinned projects, the
# row of a project whose site visits wait to be set up, which the builder
# opens, its Set up site visits, which the builder clicks, and, on that
# page, its steps
# (DashboardTourSerializer, TourIsland). It waits for the first sync and for
# a project, and shows on every visit to the dashboard until its builder
# ends it.
#
# Its steps, as Event records them under "tour" (Tours::RecordService), in
# the order a builder meets them: each stop as it shows, shown for the
# first, saw_2, saw_pin for the pinned projects, saw_3 for a project's row,
# opened for Set up site visits in its numbers, finished for the last; a
# Skip as skip_1, skip_2, skip_pin, skip_3 or skip_4 by its stop; setup as
# Set up site visits is clicked. The steps keep the five-stop tour's names,
# the pin stop added on 2026-12-16 between, so counts from before it mean
# the same stops. A skip or the last ends it for good
# (users.tour_ended_at).
module Tours
  STEPS = %w[shown skip_1 saw_2 skip_2 saw_pin skip_pin saw_3 skip_3 opened skip_4 setup finished].freeze
  ENDS = (STEPS - %w[shown saw_2 saw_pin saw_3 opened setup]).freeze

  # Whether Set up site visits shows the tour's last stop: the tour is
  # open, and its builder reached Set up site visits, the one way it leads
  # there.
  # Read from opened, which is counted before the click, so the page never
  # waits on the click's own report.
  def self.last_stop?(user)
    user.tour_ended_at.nil? && Event.named("tour").exists?(user: user, detail: "opened")
  end
end
