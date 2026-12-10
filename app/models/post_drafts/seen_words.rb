require "cgi"

module PostDrafts
  # The words a commit added where people see them, read from GitHub's patch
  # of each file it changed: the text in templates and components, and the
  # strings code hands to a label, a title, a message or an error. A draft
  # reads them to know what a feature does, which titles often do not say.
  # Comments, tests, admin pages, prompts, docs and styles are left out, and
  # so is every other line of the patch: it is never kept.
  class SeenWords
    MOST = 6
    LONGEST = 140
    KINDS = %w[erb html haml slim].index_with(:template)
                                  .merge(%w[jsx tsx vue svelte astro].index_with(:component),
                                         %w[rb js mjs cjs ts py go php ex exs swift kt dart java cs].index_with(:code)).freeze
    LOCALES = %r{(\A|/)(locales?|i18n|lang)/.+\.(ya?ml|json)\z}
    NEVER = %r{
      (\A|/)(spec|specs|test|tests|__tests__|e2e|cypress|fixtures|stories|docs?|admin|prompts|migrate|vendor|node_modules|dist|build)/
      | [._-](spec|test|stories)\.\w+\z
    }x
    # A key or a call that takes the words a person reads, then a quoted string.
    KEYED = /
      (?:\b(?:label|title|text|placeholder|alt|message|notice|alert|description|heading|subtitle|caption|tooltip|hint)\s*(?::|=>|=)
        | aria-label\s*= | submits-with\s*= | errors\.add\(:\w+, | \btoast(?:\.\w+)?\()
      \s*(["'`])((?:(?!\1).)+)\1
    /x
    # Comments, and a template's code tag, which holds keyed words alone.
    BLOCKS = { "<%#" => "%>", "<%" => "%>", "/*" => "*/", "<!--" => "-->" }.freeze
    # Tags inside a sentence, which must not split it.
    INLINE = "a|abbr|b|code|em|i|kbd|mark|s|small|span|strong|sub|sup|time|u".freeze
    LINE_COMMENT = %r{\A(\#(?!\{)|//|\*|--)}
    CODE = %r{[=;{}()\[\]|&$@`<>]|::|//}
    SQL = /\A(select|update|insert|delete|with|coalesce)\b/i
    # Class lists, paths and keys: lower case, with a dash, colon, slash or underscore.
    NAMES = %r{\A[a-z0-9\s\-_:/.\[\]#@!]+\z}

    # keyed: inside a template's code tag, where only keyed words count.
    Line = Data.define(:text, :keyed)

    def self.from(files)
      new(files).words
    end

    # files: GithubGateway::CommitFile, each with its patch when GitHub sent one.
    def initialize(files)
      @files = files
    end

    def words
      @files.select { |file| file.patch.present? && kind(file.filename) }.flat_map { |file| file_words(file) }.uniq.first(MOST)
    end

    private

    def kind(name)
      return if NEVER.match?(name)
      return :locale if LOCALES.match?(name)

      KINDS[File.extname(name).delete_prefix(".").downcase]
    end

    def file_words(file)
      kind = kind(file.filename)
      lines = file.patch.each_line.slice_before { |raw| raw.start_with?("@@") }.flat_map { |hunk| hunk_lines(hunk) }
      lines = joined(lines) if kind == :template
      lines.flat_map { |line| line_words(line, kind) }
    end

    # The lines a hunk added, less comments. A hunk that starts inside a
    # comment or a code tag shows only its end: what came before is dropped.
    def hunk_lines(hunk)
      @inside = nil
      hunk.each_with_object([]) do |raw, lines|
        next if raw.start_with?("-", "@@")

        line = raw[1..].to_s.strip
        lines.clear if @inside.nil? && orphan?(line)
        kept = @inside ? inside(line) : outside(line)
        lines << kept if kept && raw.start_with?("+")
      end
    end

    # A line in a comment or a code tag: the tag's keyed words alone count.
    def inside(line)
      kept = Line.new(line, true) if @inside == :code
      @inside = nil if BLOCKS.values.any? { |close| line.include?(close) }
      kept
    end

    def outside(line)
      @inside = opened(line)
      Line.new(line, false) unless @inside == :comment || LINE_COMMENT.match?(line)
    end

    # What the line leaves open: a comment, a template's code tag, or nothing.
    def opened(line)
      BLOCKS.each do |open, close|
        start = line.rindex(open)
        return open == "<%" ? :code : :comment if start && !line.index(close, start + open.size)
      end
      nil
    end

    # A line that closes what no line of the hunk opened.
    def orphan?(line)
      BLOCKS.slice("<%", "/*", "<!--").any? do |open, close|
        at = line.index(close)
        at && !line[0...at].include?(open)
      end
    end

    # A template's sentence can run over several lines: lines of bare text are read as one.
    def joined(lines)
      lines.slice_when { |one, other| !(bare?(one) && bare?(other)) }
           .map { |run| run.one? ? run.first : Line.new(run.map(&:text).join(" "), false) }
    end

    def bare?(line)
      !line.keyed && !CODE.match?(line.text)
    end

    def line_words(line, kind)
      found = line.text.scan(KEYED).map(&:last)
      unless line.keyed
        found += text_nodes(line.text, kind) if kind.in?(%i[template component])
        found << line.text[/\A["']?[\w.-]+["']?\s*:\s*["']?(.+?)["']?,?\z/, 1] if kind == :locale
      end
      found.compact.map { |text| clean(text) }.select { |text| visible?(text) }.map { |text| text.truncate(LONGEST, omission: "…") }
    end

    # The text between tags. In a template, a line of text with no tag counts
    # too; in a component, only text after a tag, as the rest is code.
    def text_nodes(text, kind)
      plain = text.gsub(/<%=.*?%>/, "…").gsub(/<%.*?%>/, " ").gsub(%r{</(?:#{INLINE})>}, "").gsub(/<(?:#{INLINE})\b[^<>]*>/, " ")
      plain = plain.gsub(/\{[^{}]*\}/, "…") if kind == :component
      pattern = kind == :component ? />([^<>]*)(?=<|\z)/ : /(?:\A|>)([^<>]*)(?=<|\z)/
      plain.scan(pattern).flatten.reject { |node| CODE.match?(node) }
    end

    def clean(text)
      CGI.unescapeHTML(text.gsub(/<%=.*?%>|#\{[^}]*\}|\$\{[^}]*\}|\{\{[^}]*\}\}/, "…")).squish.delete_prefix("- ")
    end

    def visible?(text)
      text.scan(/[[:alpha:]]{2,}/).size >= 2 && !SQL.match?(text) && !(NAMES.match?(text) && text.match?(%r{[-_:/]}))
    end
  end
end
