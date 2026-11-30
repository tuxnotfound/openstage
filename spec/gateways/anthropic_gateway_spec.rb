require "rails_helper"
require "support/env_helper"

RSpec.describe AnthropicGateway do
  let(:url) { "https://api.anthropic.com/v1/messages" }
  let(:usage) { { input_tokens: 9_901, cache_creation_input_tokens: 30, cache_read_input_tokens: 12, output_tokens: 307 } }

  def reply_body(content: [ { type: "text", text: "Readers can now get a weekly digest." } ], stop_reason: "end_turn")
    { id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-5", content: content,
      stop_reason: stop_reason, stop_sequence: nil, usage: usage }.to_json
  end

  def answer_with(**options)
    stub_request(:post, url).to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: reply_body(**options))
  end

  around { |example| with_env("ANTHROPIC_API_KEY" => "sk-test") { example.run } }

  describe ".configured?" do
    it "is true with a key" do
      expect(described_class).to be_configured
    end

    it "is false with none, or with the empty one a missing secret arrives as" do
      with_env("ANTHROPIC_API_KEY" => nil) { expect(described_class).not_to be_configured }
      with_env("ANTHROPIC_API_KEY" => "") { expect(described_class).not_to be_configured }
    end
  end

  describe ".reply" do
    it "sends the system prompt as one block with no cache mark, at the model's defaults, and gives back the text and its tokens" do
      stub = answer_with(content: [ { type: "thinking", thinking: "", signature: "sig" }, { type: "text", text: "  The post.\n" } ])

      expect(described_class.reply(system: "The prompt", text: "Project: shipnote"))
        .to eq({ text: "The post.", input_tokens: 9_943, output_tokens: 307 })
      expect(stub.with { |request|
        body = JSON.parse(request.body)
        request.headers["Authorization"] == "Bearer sk-test" &&
          body == { "model" => "claude-opus-5-5", "max_tokens" => 4_000, "system" => [ { "type" => "text", "text" => "The prompt" } ],
                    "messages" => [ { "role" => "user", "content" => "Project: shipnote" } ] }
      }).to have_been_requested.once
    end

    it "counts no cache tokens the reply leaves out" do
      usage.delete(:cache_creation_input_tokens)
      usage[:cache_read_input_tokens] = nil
      answer_with

      expect(described_class.reply(system: "s", text: "t")[:input_tokens]).to eq(9_901)
    end

    it "raises on a reply the model's safety stop ended" do
      answer_with(content: [], stop_reason: "refusal")

      expect { described_class.reply(system: "s", text: "t") }.to raise_error(AnthropicGateway::NoReply, /refusal/)
    end

    it "raises on a reply cut at its token limit, which holds no whole post" do
      answer_with(stop_reason: "max_tokens")

      expect { described_class.reply(system: "s", text: "t") }.to raise_error(AnthropicGateway::NoReply, /max_tokens/)
    end

    it "raises on a reply with no text" do
      answer_with(content: [ { type: "thinking", thinking: "", signature: "sig" } ])

      expect { described_class.reply(system: "s", text: "t") }.to raise_error(AnthropicGateway::NoReply, "The reply held no text")
    end

    {
      401 => ApplicationGateway::Unauthorized, 429 => ApplicationGateway::RateLimited,
      500 => ApplicationGateway::ServerError, 529 => ApplicationGateway::ServerError, 400 => ApplicationGateway::ClientError
    }.each do |status, error|
      it "raises #{error.name.demodulize} on a #{status}, and asks once" do
        stub = stub_request(:post, url).to_return(status: status, headers: { "Content-Type" => "application/json" },
                                                  body: { type: "error", error: { type: "error", message: "no" } }.to_json)

        expect { described_class.reply(system: "s", text: "t") }.to raise_error(error) { |raised| expect(raised.status).to eq(status) }
        expect(stub).to have_been_requested.once
      end
    end

    it "raises ConnectionFailed on a timeout, and asks once" do
      stub = stub_request(:post, url).to_timeout

      expect { described_class.reply(system: "s", text: "t") }.to raise_error(ApplicationGateway::ConnectionFailed)
      expect(stub).to have_been_requested.once
    end
  end
end
