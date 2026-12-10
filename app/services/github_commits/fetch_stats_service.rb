module GithubCommits
  # Reads the lines each recent commit added and removed, and the languages
  # they were in, so the week card can show how much code moved; and the
  # words it added where people see them, which a drafted post reads. A batch
  # per run, newest first; the rest wait for the next sync. A commit of the
  # drafts' week read before the words were kept is read again for them.
  class FetchStatsService < ApplicationService
    WINDOW = 8.weeks
    BATCH = 200
    LANGUAGES = {
      "rb" => "Ruby", "rake" => "Ruby", "gemspec" => "Ruby", "erb" => "ERB", "js" => "JavaScript", "mjs" => "JavaScript",
      "jsx" => "JavaScript", "ts" => "TypeScript", "tsx" => "TypeScript", "html" => "HTML", "css" => "CSS", "scss" => "SCSS",
      "py" => "Python", "go" => "Go", "rs" => "Rust", "swift" => "Swift", "kt" => "Kotlin", "java" => "Java", "php" => "PHP",
      "ex" => "Elixir", "exs" => "Elixir", "sh" => "Shell", "dart" => "Dart", "vue" => "Vue", "svelte" => "Svelte",
      "c" => "C", "h" => "C", "cpp" => "C++", "cc" => "C++", "hpp" => "C++", "cs" => "C#", "sql" => "SQL", "md" => "Markdown"
    }.freeze
    NAMED = { "Gemfile" => "Ruby", "Rakefile" => "Ruby" }.freeze
    # Files tools write, not people. A lockfile update would drown the week.
    GENERATED = %r{
      (\A|/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|Gemfile\.lock|Cargo\.lock|composer\.lock|poetry\.lock|go\.sum)\z
      | (\A|/)(vendor|node_modules|dist|build)/
      | \.min\.(js|css)\z
    }x

    # tokens: a GithubExtras::Tokens for this user.
    attr_accessor :user, :tokens
    attr_reader :fetched

    validates :user, :tokens, presence: true

    private

    def execute
      @fetched = 0
      repos = user.github_repos.index_by(&:full_name)
      pending.each do |entry|
        repo = repos[entry.repo_name]
        record(entry, repo, GithubGateway.commit_files(entry.repo_name, entry.external_id, token: tokens.for(repo)))
      rescue ApplicationGateway::Unauthorized, ApplicationGateway::RateLimited
        # Out of calls, or the token lost access. The next sync carries on.
        break
      rescue ApplicationGateway::ClientError
        # Gone from GitHub (force-pushed away, repo deleted): nothing to count.
        entry.update!(stats_fetched_at: Time.current, seen_words: [])
      end
    end

    def pending
      commits = user.entries.listed.where(source: :github, entry_type: :shipped).where.not(external_id: nil)
                    .where(repo_name: user.github_repos.included_repos.select(:full_name))
      commits.where(stats_fetched_at: nil, occurred_at: WINDOW.ago..)
             .or(commits.where(seen_words: nil, landed_at: PostDrafts::Offer::WINDOW.ago..))
             .order(occurred_at: :desc).limit(BATCH)
    end

    # A private repo's words are never kept: its code is the builder's alone.
    def record(entry, repo, files)
      counted = files.reject { |file| GENERATED.match?(file.filename) }
      entry.update!(additions: counted.sum(&:additions), deletions: counted.sum(&:deletions), files_changed: counted.size,
                    languages: languages(counted), seen_words: repo.private_repo? ? [] : PostDrafts::SeenWords.from(counted),
                    stats_fetched_at: Time.current)
      @fetched += 1
    end

    # Lines changed per language, by file extension.
    def languages(files)
      files.each_with_object(Hash.new(0)) do |file, lines|
        name = File.basename(file.filename)
        language = NAMED[name] || LANGUAGES[File.extname(name).delete_prefix(".").downcase]
        lines[language] += file.additions + file.deletions if language
      end
    end
  end
end
