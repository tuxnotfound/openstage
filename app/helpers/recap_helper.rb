# The recap's mark, from December 1 to January 31 (YearCards::Year.season?):
# its link in the header and its headline sprinkled with stars in the first
# three project colours, twinkling unless the visitor asks for less motion
# (.os-twinkle).
module RecapHelper
  STAR = "M12 0C12.6 6.6 17.4 11.4 24 12C17.4 12.6 12.6 17.4 12 24C11.4 17.4 6.6 12.6 0 12C6.6 11.4 11.4 6.6 12 0Z".freeze
  # [colour, place, size, delay]
  SPRINKLES = [
    [ "os-project-1", "-left-3 -top-2", "size-3", "0s" ],
    [ "os-project-2", "-right-3 -top-2.5", "size-2.5", "0.8s" ],
    [ "os-project-3", "-right-4 -bottom-0.5", "size-2", "1.6s" ]
  ].freeze
  # The same three, grown for the word "recap" in the recap's headline
  # (recaps/_pitch), so the menu and the headline wear one mark. All on its
  # right: on one line the headline's "2026" sits on its left.
  HEADLINE_SPRINKLES = [
    [ "os-project-1", "-right-9 -top-1", "size-6", "0s" ],
    [ "os-project-2", "-right-15 top-6", "size-3.5", "0.8s" ],
    [ "os-project-3", "-right-7 bottom-1", "size-3", "1.6s" ]
  ].freeze

  # An hour's cell in the recap's day, from none to the busiest hour's, on
  # the analytics heatmap's scale (AnalyticsCommitsSerializer).
  HEAT = %w[bg-line bg-heat-1 bg-heat-2 bg-heat-3 bg-heat-4].freeze

  # A row of the recap's records shares the width of its six columns.
  SPANS = { 1 => "lg:col-span-6", 2 => "lg:col-span-3", 3 => "lg:col-span-2" }.freeze

  # The label the header shows in season, or nil out of it.
  def recap_label
    "#{YearCards::Year.shown_on(Date.current)} recap" if YearCards::Year.season?(Date.current)
  end

  # The year in one line: "1,075 commits to 7 projects, on 107 days.", or
  # its posts when it shows no commits.
  def recap_lead(year)
    work = if year.commits.positive?
      "#{pluralize(number_with_delimiter(year.commits), 'commit')} to #{pluralize(year.projects, 'project')}"
    else
      pluralize(year.posts, "post")
    end
    "#{work}, on #{pluralize(year.active_days, 'day')}."
  end

  # The span of each record in a row, from those it shows.
  def recap_span(records)
    SPANS[records.count(&:present?)]
  end

  # "Up from $120 on January 1." (YearCards::NumbersService::Mrr).
  def mrr_change(mrr)
    was = Revenue::Money.write(mrr.first, mrr.currency)
    return "As on January 1." if was == Revenue::Money.write(mrr.last, mrr.currency)

    "#{mrr.last > mrr.first ? 'Up' : 'Down'} from #{was} on January 1."
  end

  # "10 PM" for 22.
  def hour_label(hour)
    Time.utc(2000, 1, 1, hour).strftime("%-l %p")
  end

  def heat_class(commits, most)
    HEAT[commits.zero? ? 0 : (commits * (HEAT.size - 1).to_f / most).ceil]
  end

  def sprinkled(label, stars: SPRINKLES)
    tag.span(safe_join([ label, *stars.map { |star| sprinkle(*star) } ]), class: "relative inline-block")
  end

  def sprinkle(color, place, size, delay)
    tag.svg(tag.path(d: STAR), viewBox: "0 0 24 24", aria: { hidden: true }, style: "animation-delay: #{delay}",
                               class: "os-twinkle pointer-events-none absolute #{place} #{size} #{color} fill-(--project)")
  end
end
