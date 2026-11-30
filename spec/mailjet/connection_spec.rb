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

  describe "plain HTTP warning" do
    before { described_class.instance_variable_set(:@insecure_warned, nil) }
    after { described_class.instance_variable_set(:@insecure_warned, nil) }

    it "warns once when the end point uses http://" do
      expect(described_class).to receive(:warn)
        .with("[mailjet] http://api.mailjet.com uses plain HTTP, which sends your API keys and data unencrypted. Set end_point or url: to an https:// URL instead.")
        .once
        .and_return(nil)

      connection = described_class.new("http://api.mailjet.com/v3/REST/contact", "key", "secret", options)
      connection[42]
      described_class.new("http://api.mailjet.com/v3/REST/sender", "key", "secret", options)
    end

    it "matches the scheme case-insensitively" do
      expect(described_class).to receive(:warn).with(/\A\[mailjet\] HTTP:\/\/api\.mailjet\.com uses plain HTTP/).once.and_return(nil)

      described_class.new("HTTP://api.mailjet.com/v3/REST/contact", "key", "secret", options)
    end

    it "does not warn for https://" do
      expect(described_class).not_to receive(:warn)

      connection
    end

    it "warns when Mailjet.config.end_point uses http://" do
      original = Mailjet.config.end_point
      Mailjet.config.end_point = "http://api.mailjet.com"
      expect(described_class).to receive(:warn).with(/\A\[mailjet\] http:\/\/api\.mailjet\.com uses plain HTTP/).once.and_return(nil)

      Mailjet::Contact.connection(Mailjet::Contact.define_options)
    ensure
      Mailjet.config.end_point = original
    end

    it "warns when a call passes an http:// url:" do
      expect(described_class).to receive(:warn).with(/\A\[mailjet\] http:\/\/example\.com uses plain HTTP/).once.and_return(nil)

      Mailjet::Contact.connection(Mailjet::Contact.define_options(url: "http://example.com"))
    end
  end
end
