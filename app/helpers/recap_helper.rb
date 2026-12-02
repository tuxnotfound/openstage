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

  # The label the header shows in season, or nil out of it.
  def recap_label
    "#{YearCards::Year.shown_on(Date.current)} recap" if YearCards::Year.season?(Date.current)
  end

  def sprinkled(label, stars: SPRINKLES)
    tag.span(safe_join([ label, *stars.map { |star| sprinkle(*star) } ]), class: "relative inline-block")
  end

  def sprinkle(color, place, size, delay)
    tag.svg(tag.path(d: STAR), viewBox: "0 0 24 24", aria: { hidden: true }, style: "animation-delay: #{delay}",
                               class: "os-twinkle pointer-events-none absolute #{place} #{size} #{color} fill-(--project)")
  end
end
