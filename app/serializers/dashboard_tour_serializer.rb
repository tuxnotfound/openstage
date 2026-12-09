# The dashboard's tour (Tours), as its script draws it (TourIsland) on one
# page: where it reports its steps, its cards on that page in order, and
# how many stops it has. The dashboard has
# the first four stops, Set up site visits the fifth.
#
# Each card names the part of the page it points at (its data-tour), the
# part to point at when that one is not on the page, the stop it belongs
# to, the step it reports as it shows (Tours::STEPS), and what moves it on: Next; the numbers of a project whose site
# visits wait to be set up opening; its Set up site visits clicked, which
# opens that page; or Done. At the third and fourth, Next clicks what the
# card rings, as the builder can. The third and fourth go
# back to the third while no Set up site visits is open.
class DashboardTourSerializer < ApplicationSerializer
  include Rails.application.routes.url_helpers

  DASHBOARD = [
    { anchor: "entry", fallback: "entry", stop: 1, step: "shown", action: "next", title: "Post what you build",
      text: "Write a line when you ship, launch or decide something. It shows on your stage beside your commits." },
    { anchor: "stage", fallback: "projects", stop: 2, step: "saw_2", action: "next", title: "Pick what your stage shows",
      text: "Each project has a switch. Turn one off and visitors stop seeing it." },
    { anchor: "project", fallback: "projects", stop: 3, step: "saw_3", action: "open", until: "setup", title: "Open a project",
      text: "Pick this project to see its numbers." },
    { anchor: "setup", fallback: "numbers", stop: 4, step: "opened", action: "click", until: "setup", title: "Set up its site visits",
      text: "Pick Set up site visits. Its steps are on the next page." }
  ].freeze

  SETUP = [
    { anchor: "steps", fallback: "steps", stop: 5, step: "finished", action: "done", title: "Follow these steps",
      text: "Three steps and your site's visits start counting. That's the end of the tour." }
  ].freeze

  WORDS = { next: "Next", skip: "Skip", done: "Done" }.freeze

  # on: :dashboard or :setup, the page it draws on.
  def initialize(on:)
    @on = on
  end

  def attributes
    { path: dashboard_tour_path, stops: @on == :setup ? SETUP : DASHBOARD, count: SETUP.last[:stop], words: WORDS }
  end
end
