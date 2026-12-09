# The dashboard's tour, for a builder who has just signed up: five stops,
# the entry box, a project's switch for the stage, the row of a project
# whose site visits wait to be set up, which the builder opens, its Set up
# site visits, which the builder clicks, and, on that page, its steps
# (DashboardTourSerializer, TourIsland). It waits for the first sync and for
# a project, and shows on every visit to the dashboard until its builder
# ends it.
#
# Its steps, as Event records them under "tour" (Tours::RecordService), in
# the order a builder meets them: shown as its first stop opens; skip_1 to
# skip_4 as Skip is pressed at that stop; opened as the numbers with a Set
# up site visits open at its third; setup as that is clicked at its fourth;
# finished as its fifth shows. A skip or the fifth ends it for good
# (users.tour_ended_at).
module Tours
  STEPS = %w[shown skip_1 skip_2 skip_3 opened skip_4 setup finished].freeze
  ENDS = (STEPS - %w[shown opened setup]).freeze

  # Whether Set up site visits shows the tour's fifth stop: the tour is
  # open, and its builder reached its fourth, the one way it leads there.
  # Read from opened, which is counted before the click, so the page never
  # waits on the click's own report.
  def self.last_stop?(user)
    user.tour_ended_at.nil? && Event.named("tour").exists?(user: user, detail: "opened")
  end
end
