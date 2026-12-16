module Projects
  # The numbers a project's card and page show as they stand, beside its
  # chart and never drawn on it: its stars on GitHub, and its npm downloads
  # over the last week npm counted. Each shows only while above zero, and its
  # builder hides it as they hide a chart's number (GithubRepo#hidden_numbers).
  module Facts
    # one: its name after a count of one ("1 star").
    Fact = Data.define(:key, :label, :one, :source)

    ALL = [
      Fact.new(key: "stars", label: "Stars", one: "star", source: "GitHub"),
      Fact.new(key: "downloads", label: "Weekly downloads", one: "weekly download", source: "npm")
    ].freeze
    KEYS = ALL.map(&:key).freeze

    def self.find(key)
      ALL.find { |fact| fact.key == key }
    end
  end
end
