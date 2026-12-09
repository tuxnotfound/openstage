module Tours
  # Where the builders in the scope left the dashboard's tour, for /admin:
  # who saw it, who skipped it at each stop, who went on at its third and
  # fourth, and who reached its fifth, each builder once. One who saw it and
  # has none of the ends left the page mid-tour; it opens again on their
  # next visit.
  class Funnel
    Row = Data.define(:key, :label, :count)

    LABELS = {
      "shown" => "Saw the tour",
      "skip_1" => "Skipped at stop 1, the entry box",
      "skip_2" => "Skipped at stop 2, the stage switch",
      "skip_3" => "Skipped at stop 3, a project's row",
      "opened" => "Opened a project's numbers at stop 3",
      "skip_4" => "Skipped at stop 4, Set up site visits",
      "setup" => "Clicked Set up site visits at stop 4",
      "finished" => "Saw stop 5, the steps, and ended it"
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
