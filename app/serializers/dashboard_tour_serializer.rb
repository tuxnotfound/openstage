# The dashboard's tour (Tours), as its script draws it (TourIsland) on one
# page: where it reports its steps, its cards on that page in order, and
# how many stops it has. The dashboard has
# the first five stops, Set up site visits the sixth.
#
# Each card names the part of the page it points at (its data-tour), the
# part to point at when that one is not on the page, the stop it belongs
# to, the step it reports as it shows and the one a Skip reports there
# (Tours::STEPS), and what moves it on: Next; the numbers of a project whose site
# visits wait to be set up opening; its Set up site visits clicked, which
# opens that page; or Done. At the fourth and fifth, Next clicks what the
# card rings, as the builder can. The fourth and fifth go
# back to the fourth while no Set up site visits is open.
class DashboardTourSerializer < ApplicationSerializer
  include Rails.application.routes.url_helpers

  DASHBOARD = [
    { anchor: "entry", fallback: "entry", stop: 1, step: "shown", skip: "skip_1", action: "next", title: "Post what you build",
      text: "Write a line when you ship, launch or decide something. It shows on your stage beside your commits." },
    { anchor: "stage", fallback: "projects", stop: 2, step: "saw_2", skip: "skip_2", action: "next", title: "Pick what your stage shows",
      text: "Each project has a switch. Turn one off and visitors stop seeing it." },
    { anchor: "pin", fallback: "projects", stop: 3, step: "saw_pin", skip: "skip_pin", action: "next", title: "Pin your main projects",
      text: "Pinned projects get a colour and a card on your stage, in this order. Drag one to move it. Pin or unpin a project in its numbers." },
    { anchor: "project", fallback: "projects", stop: 4, step: "saw_3", skip: "skip_3", action: "open", until: "setup", title: "Open a project",
      text: "Pick this project to see its numbers." },
    { anchor: "setup", fallback: "numbers", stop: 5, step: "opened", skip: "skip_4", action: "click", until: "setup", title: "Set up its site visits",
      text: "Pick Set up site visits. Its steps are on the next page." }
  ].freeze

  SETUP = [
    { anchor: "steps", fallback: "steps", stop: 6, step: "finished", action: "done", title: "Follow these steps",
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
