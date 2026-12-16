require "mailjet_spec_helper"
require "webmock/rspec"

RSpec.describe Mailjet::Connection do
  let(:end_point) { "https://api.mailjet.com/v3/REST/contact" }
  let(:options) { { public_operations: [:get] } }

  subject(:connection) { described_class.new(end_point, "key", "secret", options) }

  describe "TLS" do
    it "verifies server certificates" do
      expect(connection.adapter.ssl.verify?).to be true
    end

    it "keeps verifying certificates on sub-resource connections" do
      expect(connection[42].adapter.ssl.verify?).to be true
    end
  end

  describe "timeouts" do
    it "leaves Faraday's defaults alone when no timeout is given" do
      expect(connection.adapter.options.open_timeout).to be_nil
      expect(connection.adapter.options.read_timeout).to be_nil
    end

    context "with open_timeout and read_timeout" do
      let(:options) { { public_operations: [:get], open_timeout: 2, read_timeout: 10 } }

      it "sets them on the Faraday request options" do
        expect(connection.adapter.options.open_timeout).to eq 2
        expect(connection.adapter.options.read_timeout).to eq 10
      end

      it "keeps them on sub-resource connections" do
        expect(connection[42].adapter.options.read_timeout).to eq 10
      end

      it "raises Mailjet::CommunicationError when the API does not answer in time" do
        stub_request(:get, end_point).to_timeout

        expect { connection.get }.to raise_error(Mailjet::CommunicationError)
      end
    end
  end

  describe "timeout options on resources" do
    it "passes read_timeout and open_timeout from a call to the connection" do
      expect(Mailjet::Connection).to receive(:new)
        .with(anything, anything, anything, hash_including(open_timeout: 2, read_timeout: 10))
        .and_call_original

      Mailjet::Contact.connection(Mailjet::Contact.define_options(open_timeout: 2, read_timeout: 10))
    end
  end

  describe "credentials in errors" do
    let(:api_key) { "public-key-123" }
    let(:secret_key) { "secret-key-456" }
    let(:encoded) { ["#{api_key}:#{secret_key}"].pack("m0") }
    let(:options) { { public_operations: [:get, :post] } }

    subject(:connection) { described_class.new(end_point, api_key, secret_key, options) }

    def raised_error
      yield
    rescue Mailjet::CommunicationError => e
      e
    else
      raise "expected Mailjet::CommunicationError"
    end

    {
      400 => Mailjet::BadRequest,
      401 => Mailjet::Unauthorized,
      404 => Mailjet::CommunicationError,
      500 => Mailjet::CommunicationError,
    }.each do |status, error_class|
      context "after a #{status}" do
        before do
          stub_request(:any, end_point)
            .to_return(status: status, body: '{"ErrorMessage": "nope"}', headers: { "Content-Type" => "application/json" })
        end

        it "raises #{error_class} without the key, the secret or the Basic credentials" do
          error = raised_error { connection.get }

          expect(error).to be_a(error_class)
          [error.message, error.inspect, error.object.inspect].each do |text|
            expect(text).not_to include(api_key)
            expect(text).not_to include(secret_key)
            expect(text).not_to include(encoded)
          end
        end

        it "keeps Faraday's message, with the method and URL where Faraday adds them" do
          plain = Faraday.new(end_point) { |conn| conn.response :raise_error, include_request: true }
          faraday_message = begin
            plain.get
          rescue Faraday::Error => e
            e.message
          end

          expect(raised_error { connection.get }.message).to start_with(faraday_message)
        end

        it "keeps the other request headers and marks Authorization as filtered" do
          error = raised_error { connection.post("{}", "Content-Type" => "application/json") }
          headers = error.object.response[:request][:headers]

          expect(headers["Authorization"]).to eq("[FILTERED]")
          expect(headers["Content-Type"]).to eq("application/json")
        end
      end
    end

    it "still sends the credentials to the API" do
      stub_request(:get, end_point).with(basic_auth: [api_key, secret_key]).to_return(status: 200, body: "{}")

      expect(connection.get.status).to eq(200)
    end
  end

  describe "plain HTTP" do
    let(:message) { "[mailjet] http://api.mailjet.com uses plain HTTP, which would send your API keys and data unencrypted. Set end_point or url: to https://api.mailjet.com instead." }

    it "raises when the end point uses http://" do
      expect { described_class.new("http://api.mailjet.com/v3/REST/contact", "key", "secret", options) }
        .to raise_error(ArgumentError, message)
    end

    it "matches the scheme case-insensitively" do
      expect { described_class.new("HTTP://api.mailjet.com/v3/REST/contact", "key", "secret", options) }
        .to raise_error(ArgumentError, /\A\[mailjet\] HTTP:\/\/api\.mailjet\.com uses plain HTTP.*to https:\/\/api\.mailjet\.com instead\.\z/)
    end

    it "keeps credentials in the URL out of the message" do
      expect { described_class.new("http://user:pass@api.mailjet.com/v3", "key", "secret", options) }
        .to raise_error(ArgumentError) { |e| expect(e.message).not_to include("user", "pass") }
    end

    it "strips the whole password when it contains an unescaped @" do
      expect { described_class.new("http://user:p@ss@api.mailjet.com/v3", "key", "secret", options) }
        .to raise_error(ArgumentError, message)
    end

    ["http://user:pa/ss@api.mailjet.com", "http://user:80/ss@api.mailjet.com", "http://user:pa?ss@api.mailjet.com", "http://user:pa#ss@api.mailjet.com"].each do |url|
      it "leaves the URL out of the message when credentials can't be separated (#{url})" do
        expect { described_class.new(url, "key", "secret", options) }
          .to raise_error(ArgumentError, "[mailjet] The URL uses plain HTTP, which would send your API keys and data unencrypted. Set end_point or url: to an https:// URL instead.")
      end
    end

    it "accepts https://" do
      expect { connection }.not_to raise_error
    end

    ["http://localhost:3000/v3", "http://127.0.0.1/v3", "http://[::1]:8080/v3", "http://LOCALHOST/v3"].each do |url|
      it "accepts #{url} for local mock servers" do
        expect { described_class.new(url, "key", "secret", options) }.not_to raise_error
      end
    end

    it "does not treat a host that starts with localhost as loopback" do
      expect { described_class.new("http://localhost.example.com/v3", "key", "secret", options) }
        .to raise_error(ArgumentError, /localhost\.example\.com/)
    end

    it "raises when a call passes an http:// url:" do
      expect { Mailjet::Contact.connection(Mailjet::Contact.define_options(url: "http://example.com")) }
        .to raise_error(ArgumentError, /\A\[mailjet\] http:\/\/example\.com uses plain HTTP/)
    end

    it "accepts an http:// url: for a loopback host" do
      connection = Mailjet::Contact.connection(Mailjet::Contact.define_options(url: "http://127.0.0.1:4567"))

      expect(connection.uri.to_s).to eq("http://127.0.0.1:4567/v3/REST/contact")
    end
  end
end
