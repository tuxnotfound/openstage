module YearCards
  # A builder's year beyond GitHub, for their own recap page alone, never its
  # pictures: the visits to their projects' websites and their MRR, as their
  # analytics counts them (Analytics::CountService). Free counts one
  # project's site visits, Pro every project's. Days are in their zone.
  class NumbersService < ApplicationService
    # since: the first day a visit counted, when after January 1; best: the
    # most visits in a day, on best_day.
    Visits = Data.define(:total, :since, :best_day, :best)
    # MRR in the currency most of it is in, in its units: on January 1
    # (first) and on the last day read in the year (last), with the paying
    # customers then.
    Mrr = Data.define(:first, :last, :currency, :customers)

    attr_accessor :user, :year
    # visits: Visits, nil with none. mrr: Mrr, nil with none in the year.
    attr_reader :visits, :mrr

    validates :user, :year, presence: true

    private

    def execute
      count = Analytics::CountService.new(user: user, from: span.first, numbers: %w[visits mrr customers], sites: sites)
      count.call
      @visits = visits_of(by_day(count.counts["visits"]))
      @mrr = mrr_of(count) if count.through
    end

    def span
      @span ||= Date.new(year, 1, 1)..[ Date.new(year, 12, 31), Time.current.in_time_zone(user.zone).to_date ].min
    end

    # As analytics reads them: Free's one project, Pro's every one.
    def sites
      Array(SiteVisits::Slot.new(user).repo&.id) unless user.pro?
    end

    # { date => the projects' sum } over the year.
    def by_day(pages)
      (pages || {}).values.each_with_object(Hash.new(0)) do |days, sums|
        days.each { |date, count| sums[date] += count if span.cover?(date) }
      end
    end

    def visits_of(days)
      total = days.values.sum
      return if total.zero?

      first = days.select { |_date, count| count.positive? }.keys.min
      date, best = days.min_by { |day, count| [ -count, day ] }
      Visits.new(total: total, since: (first if first > span.first), best_day: date, best: best)
    end

    def mrr_of(count)
      mrr = by_day(count.counts["mrr"])
      return if mrr.values.none?(&:positive?)

      last = [ span.last, count.through ].min
      Mrr.new(first: mrr[span.first], last: mrr[last], currency: count.currency, customers: by_day(count.counts["customers"])[last])
    end
  end
end
