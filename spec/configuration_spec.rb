require "mailjet_spec_helper"

RSpec.describe Mailjet::Configuration do
  def reset_config
    Mailjet.send(:remove_const, :Configuration) if Mailjet.const_defined?(:Configuration)
    load "mailjet/configuration.rb"
  end

  before(:each) do
    reset_config
  end

  after(:all) do
    reset_config
  end

  it "sets default configuration settings" do
    expect(Mailjet.config.api_version).to eq "v3"
    expect(Mailjet.config.sandbox_mode).to eq false
    expect(Mailjet.config.end_point).to eq "https://api.mailjet.com"
    expect(Mailjet.config.perform_api_call).to eq true
  end

  it "overrides default configuration settings" do
    Mailjet.configure do |config|
      config.api_version = "new version"
      config.sandbox_mode = true
      config.end_point = "custom endpoint"
      config.perform_api_call = false
    end

    expect(Mailjet.config.api_version).to eq "new version"
    expect(Mailjet.config.sandbox_mode).to eq true
    expect(Mailjet.config.end_point).to eq "custom endpoint"
    expect(Mailjet.config.perform_api_call).to eq false
  end

  describe "end_point=" do
    around do |example|
      original = Mailjet.config.end_point
      example.run
    ensure
      Mailjet.config.end_point = original
    end

    it "raises for an http:// end point and keeps the previous value" do
      expect { Mailjet.config.end_point = "http://api.mailjet.com" }
        .to raise_error(ArgumentError, /Set end_point or url: to https:\/\/api\.mailjet\.com instead/)
      expect(Mailjet.config.end_point).to eq "https://api.mailjet.com"
    end

    it "accepts https:// and loopback http:// end points" do
      Mailjet.config.end_point = "https://api.us.mailjet.com"
      expect(Mailjet.config.end_point).to eq "https://api.us.mailjet.com"

      Mailjet.config.end_point = "http://localhost:3000"
      expect(Mailjet.config.end_point).to eq "http://localhost:3000"
    end
  end
end
