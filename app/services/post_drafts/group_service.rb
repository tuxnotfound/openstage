module PostDrafts
  # Puts a project's commits of the last seven days into features, for the
  # builder to pick what a draft is about: one call to a small model, kept,
  # so the same commits are never grouped twice. It refuses as a draft does.
  class GroupService < AskService
    PROMPT = Rails.root.join("config/prompts/post_draft_features.md")
    MODEL = Anthropic::Model::CLAUDE_HAIKU_5_5
    # A feature's line: its name, a colon, its commits' numbers.
    LINE = /\A[-*\s]*(?<name>.+?)\s*:\s*(?<numbers>\d+(?:\s*,\s*\d+)*)\s*\.?\z/
    NAME = 60
    # The commits a reply left out, together last.
    REST = "Other changes".freeze

    attr_reader :grouping

    private

    def execute
      commits = offer.commits_for(repo).sort_by { |commit| [ commit.occurred_at, commit.id ] }
      @grouping = user.post_draft_groupings.where(github_repo: repo).covering(commits.map(&:id)) || group(commits)
    rescue ApplicationGateway::Error => error
      report(error)
      errors.add(:base, FAILED)
    end

    def group(commits)
      reply = AnthropicGateway.reply(system: PROMPT.read, text: text(commits), model: MODEL)
      user.post_draft_groupings.create!(github_repo: repo, commit_ids: commits.map(&:id), features: features(reply[:text], commits),
                                        input_tokens: reply[:input_tokens], output_tokens: reply[:output_tokens])
    end

    def text(commits)
      [ "Project: #{repo.name}", ("About: #{repo.project_description}" if repo.project_description.present?), "",
        "Commits, oldest first:", *commits.each_with_index.map { |commit, index| "#{index + 1}. #{commit.title}" } ].compact.join("\n") + "\n"
    end

    # A commit counts once, in the first feature that names it.
    def features(reply, commits)
      taken = Set.new
      named = reply.lines.filter_map { |line| LINE.match(line.strip) }.filter_map do |match|
        places = numbers(match).select { |place| place < commits.size && taken.add?(place) }
        { "name" => match[:name].truncate(NAME), "ids" => commits.values_at(*places).map(&:id) } if places.any?
      end
      rest = commits.each_index.reject { |place| taken.include?(place) }
      rest.any? ? [ *named, { "name" => REST, "ids" => commits.values_at(*rest).map(&:id) } ] : named
    end

    # A line's commit numbers, counted from one, as places counted from zero.
    def numbers(match)
      match[:numbers].split(",").map { |number| number.to_i - 1 }.reject(&:negative?)
    end
  end
end
