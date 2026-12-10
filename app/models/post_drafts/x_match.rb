module PostDrafts
  # Whether a post on X is the draft the builder sent there: the same words,
  # whatever they changed in X's box. Counts the words of three letters or
  # more the two share against the shorter of them, so a post cut down to
  # fit X still matches, and asks for five shared at least, so a short post
  # that happens to use a few of the draft's words does not.
  class XMatch
    SHARED = 0.6
    LEAST = 5
    LINK = %r{https?://\S+}

    def initialize(sent)
      @sent = words(sent)
    end

    def match?(text)
      posted = words(text)
      shared = (@sent & posted).size
      shared >= LEAST && shared >= SHARED * [ @sent.size, posted.size ].min
    end

    private

    def words(text)
      text.to_s.downcase.gsub(LINK, " ").scan(/[[:alnum:]']+/).map { |word| word.delete("'") }.select { |word| word.size >= 3 }.to_set
    end
  end
end
