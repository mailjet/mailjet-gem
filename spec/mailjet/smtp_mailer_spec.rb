require 'mailjet'
require 'mailjet/mailer'
require 'mailjet_spec_helper'

RSpec.describe Mailjet::Mailer do
  def smtp_session(options = {})
    described_class.new({ api_key: "key", secret_key: "secret" }.merge(options)).send(:build_smtp_session)
  end

  it "uses the Mailjet relay and the given keys" do
    settings = described_class.new(api_key: "key", secret_key: "secret").settings

    expect(settings).to include(address: "in-v3.mailjet.com", port: 587, user_name: "key", password: "secret")
  end

  it "requires STARTTLS by default" do
    expect(smtp_session.starttls_always?).to eq(true)
  end

  [{ enable_starttls_auto: true }, { tls: false }, { ssl: false }, { tls: nil, ssl: nil }].each do |options|
    it "still requires STARTTLS with #{options}" do
      expect(smtp_session(options).starttls_always?).to eq(true)
    end
  end

  it "uses STARTTLS only when offered if the options ask for that" do
    smtp = smtp_session(enable_starttls: nil, enable_starttls_auto: true)

    expect(smtp.starttls_always?).to eq(false)
    expect(smtp.starttls_auto?).to eq(true)
  end

  [{ enable_starttls: false, enable_starttls_auto: false }, { enable_starttls_auto: false }, { enable_starttls: false }].each do |options|
    it "does not use STARTTLS when the options turn it off with #{options}" do
      expect(smtp_session(options).starttls?).to be_falsey
    end
  end

  [:tls, :ssl].each do |key|
    it "uses SMTPS without STARTTLS when #{key}: is true" do
      smtp = smtp_session(port: 465, key => true)

      expect(smtp.tls?).to eq(true)
      expect(smtp.starttls_always?).to be_falsey
    end
  end
end
