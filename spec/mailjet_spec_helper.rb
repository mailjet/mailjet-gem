require "bundler/setup"
require "mailjet"
require "dotenv"
require 'yajl'
require "vcr"
Bundler.setup

Dotenv.load

Mailjet.configure do |config|
  config.api_key = ENV["MJ_APIKEY_PUBLIC"]
  config.secret_key = ENV["MJ_APIKEY_PRIVATE"]
  config.api_version = "v3"
  config.default_from = "pilot@example.com"
end

VCR.configure do |c|
  c.cassette_library_dir = "spec/cassettes"
  c.hook_into :webmock

  c.default_cassette_options = {
    :match_requests_on => [:uri, :method, :body],
  }

  c.filter_sensitive_data("<BASIC>") do |interaction|
    interaction.request.headers["Authorization"].first
  end

  c.filter_sensitive_data("<PUBLIC_KEY>") do |interaction|
    begin
      body = Yajl::Parser.parse(interaction.response.body)
      data = body.fetch("Data", []).first || {}

      data["APIKey"]
    rescue
      nil
    end
  end

  c.filter_sensitive_data("<PRIVATE_KEY>") do |interaction|
    begin
      body = Yajl::Parser.parse(interaction.response.body)
      data = body.fetch("Data", []).first || {}

      data["SecretKey"]
    rescue
      nil
    end
  end

  c.configure_rspec_metadata!
end

RSpec.configure do |config|
  # keep deprecation warnings from deprecated resources out of the suite output
  config.before do
    allow(Warning).to receive(:warn).and_call_original
    allow(Warning).to receive(:warn).with(/\A\[mailjet\] .+ is deprecated/, any_args)
  end
end
