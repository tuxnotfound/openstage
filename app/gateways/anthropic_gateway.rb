# Anthropic's Messages API, through the anthropic gem, which brings its own TLS
# verification. Its errors come out as ApplicationGateway's, so callers rescue
# one family whatever the API. One call a drafted post, when a builder asks,
# and a smaller one before it to put a project's commits into features.
class AnthropicGateway < ApplicationGateway
  # The model the drafts were tested on (notes/DRAFT_TEST.md), at its own
  # defaults: no thinking setting and no effort, which the test measured.
  MODEL = Anthropic::Model::CLAUDE_OPUS_5_5
  # The test's largest reply was 985 tokens, thinking included.
  MAX_TOKENS = 4_000
  # The call answers within the page's request, and kamal-proxy waits 30 s
  # for a response by default; the test's calls took 2 to 10 s. No retry.
  TIMEOUT = 25

  # The reply ended any other way is cut short or refused: no post in it.
  class NoReply < Error; end

  # Whether there is a key to call with. A secret missing from .env.kamal
  # arrives as an empty string, which is none.
  def self.configured?
    ENV["ANTHROPIC_API_KEY"].present?
  end

  # The model's answer to one text under a system prompt, and the tokens it
  # took: in, all three input counts added (plain, cache writes and reads),
  # and out, thinking included. The drafts' model unless one is named.
  def self.reply(system:, text:, model: MODEL)
    message = client.messages.create(model: model, max_tokens: MAX_TOKENS, system_: [ { type: "text", text: system } ],
                                     messages: [ { role: "user", content: text } ])
    { text: answer(message), input_tokens: input_tokens(message.usage), output_tokens: message.usage.output_tokens }
  rescue Anthropic::Errors::APIError => error
    raise translate(error)
  end

  def self.client
    Anthropic::Client.new(api_key: ENV.fetch("ANTHROPIC_API_KEY"), timeout: TIMEOUT, max_retries: 0)
  end
  private_class_method :client

  def self.answer(message)
    raise NoReply, "The model stopped: #{message.stop_reason}" unless message.stop_reason == :end_turn

    text = message.content.select { |block| block.type == :text }.map(&:text).join.strip
    text.presence || raise(NoReply, "The reply held no text")
  end
  private_class_method :answer

  def self.input_tokens(usage)
    usage.input_tokens + usage.cache_creation_input_tokens.to_i + usage.cache_read_input_tokens.to_i
  end
  private_class_method :input_tokens

  # No HTTP status means the request never got an answer: refused, or out of time.
  def self.translate(error)
    status = error.status
    error_class = status ? error_class_for(status) : ConnectionFailed
    error_class.new(error.message, status: status, body: error.body)
  end
  private_class_method :translate
end
