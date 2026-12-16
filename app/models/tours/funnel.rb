module Tours
  # Where the builders in the scope left the dashboard's tour, for /admin:
  # who saw each stop, who skipped at it, and who clicked Set up site visits
  # at the fifth, each builder once. The pin stop came on 2026-12-16; a
  # builder who started the tour before has no count there. One who saw a stop and nothing after
  # it left the page there; it opens again on their next visit.
  class Funnel
    Row = Data.define(:key, :label, :count)

    LABELS = {
      "shown" => "Saw stop 1, the entry box",
      "skip_1" => "Skipped at stop 1",
      "saw_2" => "Saw stop 2, the stage switch",
      "skip_2" => "Skipped at stop 2",
      "saw_pin" => "Saw stop 3, the pinned projects",
      "skip_pin" => "Skipped at stop 3",
      "saw_3" => "Saw stop 4, a project's row",
      "skip_3" => "Skipped at stop 4",
      "opened" => "Saw stop 5, Set up site visits in a project's numbers",
      "skip_4" => "Skipped at stop 5",
      "setup" => "Clicked Set up site visits at stop 5",
      "finished" => "Saw stop 6, the steps, and ended it"
    }.freeze

    def initialize(builders)
      @events = Event.named("tour").where(user_id: builders.select(:id))
    end

    def rows
      counts = @events.group(:detail).distinct.count(:user_id)
      STEPS.map { |step| Row.new(key: step, label: LABELS.fetch(step), count: counts.fetch(step, 0)) }
    end
  end
end
