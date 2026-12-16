require 'mailjet'
require 'mailjet/mailer'
require 'mailjet_spec_helper'

RSpec.describe Mailjet::Mailer do
  it "requires STARTTLS by default" do
    settings = described_class.new(api_key: "key", secret_key: "secret").settings

    expect(settings[:enable_starttls]).to eq(:always)
    expect(settings[:enable_starttls_auto]).to be_nil
    expect(settings).to include(address: "in-v3.mailjet.com", port: 587, user_name: "key", password: "secret")
  end

  it "lets delivery method options override STARTTLS" do
    settings = described_class.new(enable_starttls: :auto).settings

    expect(settings[:enable_starttls]).to eq(:auto)
  end

  it "leaves STARTTLS off for SMTPS so mail accepts the settings" do
    settings = described_class.new(port: 465, tls: true).settings

    expect(settings[:enable_starttls]).to be_nil
    expect(settings[:tls]).to eq(true)
  end

  it "builds an SMTP session that requires STARTTLS" do
    smtp = described_class.new(api_key: "key", secret_key: "secret").send(:build_smtp_session)

    expect(smtp.starttls_always?).to eq(true)
  end
end
