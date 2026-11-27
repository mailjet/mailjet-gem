require "mailjet_spec_helper"

RSpec.describe Mailjet::Eventcallbackurl do
  let(:connection) { instance_double("Connection") }
  let(:response_body) do
    '{"Count":1,"Data":[{"APIKeyID":1,"EventType":"open","ID":7,"IsBackup":false,"Status":"alive","Url":"https://example.com/hook","Version":1}],"Total":1}'
  end
  let(:response) { instance_double(Faraday::Response, body: response_body) }

  before do
    Mailjet.config.api_version = "v3"
    described_class.connection = connection
    allow(connection).to receive(:post).and_return(response)
  end

  after do
    described_class.connection = nil
    described_class.version = nil
  end

  describe ".create" do
    it "keeps the Version field of the response on the instance" do
      callback = described_class.create(event_type: "open", url: "https://example.com/hook")

      expect(callback.attributes["version"]).to eq 1
      expect(callback.attributes["url"]).to eq "https://example.com/hook"
    end

    it "does not change the API version of later calls (#267)" do
      described_class.create(event_type: "open", url: "https://example.com/hook")

      expect(described_class.version).to be_nil
      expect(described_class.define_options[:version]).to eq "v3"
      expect(Mailjet::Contact.define_options[:version]).to eq "v3"
    end
  end
end
