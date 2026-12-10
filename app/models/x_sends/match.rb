module XSends
  # Whether a post on X is what the builder sent there: the same words,
  # whatever they changed in X's box. Counts the words of three letters or
  # more the two share against the shorter of them, so a post cut down to
  # fit X still matches, and asks for five shared at least, so a short post
  # that happens to use a few of its words does not. What was sent with
  # fewer than five such words, a typed entry's one line, matches a post
  # that has every one of them.
  class Match
    SHARED = 0.6
    LEAST = 5
    LINK = %r{https?://\S+}

    def initialize(sent)
      @sent = words(sent)
    end

    def match?(text)
      posted = words(text)
      shared = (@sent & posted).size
      shared.positive? && shared >= [ LEAST, @sent.size ].min && shared >= SHARED * [ @sent.size, posted.size ].min
    end

    private

    def words(text)
      text.to_s.downcase.gsub(LINK, " ").scan(/[[:alnum:]']+/).map { |word| word.delete("'") }.select { |word| word.size >= 3 }.to_set
    end
  end
end
