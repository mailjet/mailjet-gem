require 'socket'
require 'mailjet'
require 'mailjet/mailer'
require 'mailjet_spec_helper'

# delivers through ActionMailer to a local SMTP server that does not offer STARTTLS
RSpec.describe "ActionMailer delivery through Mailjet::Mailer" do
  let(:server) { TCPServer.new("127.0.0.1", 0) }
  let(:commands) { [] }
  let!(:server_thread) { Thread.new { serve(server.accept) } }

  let(:mailer) do
    Class.new(ActionMailer::Base) do
      def self.name
        "StarttlsTestMailer"
      end

      def hello(options)
        mail(from: "from@example.com", to: "to@example.com", subject: "Hello", body: "Hello", delivery_method_options: options)
      end
    end
  end

  after do
    server_thread.kill
    server.close
  end

  def serve(client)
    client.write("220 localhost\r\n")
    while (line = client.gets)
      commands << line[/\A\w+/].upcase
      case commands.last
      when "EHLO" then client.write("250-localhost\r\n250 AUTH PLAIN\r\n")
      when "AUTH" then client.write("235 OK\r\n")
      when "DATA"
        client.write("354 Go ahead\r\n")
        nil until client.gets == ".\r\n"
        client.write("250 OK\r\n")
      when "QUIT"
        client.write("221 Bye\r\n")
        break
      else client.write("250 OK\r\n")
      end
    end
  ensure
    client.close
  end

  def deliver(settings: {}, options: {})
    mailer.delivery_method = :mailjet
    mailer.raise_delivery_errors = true
    mailer.mailjet_settings = { address: "127.0.0.1", port: server.addr[1], api_key: "key", secret_key: "secret" }.merge(settings)
    mailer.hello(options).deliver_now
  end

  {
    "by default" => {},
    "with enable_starttls_auto: true" => { settings: { enable_starttls_auto: true } },
    "with keys passed per email" => { options: { api_key: "other", secret_key: "other" } },
  }.each do |description, arguments|
    it "fails before sending the keys #{description}" do
      expect { deliver(**arguments) }.to raise_error(Net::SMTPUnsupportedCommand, /STARTTLS/)
      expect(commands).to include("EHLO")
      expect(commands).not_to include("AUTH")
    end
  end

  {
    "in the app settings" => { settings: { enable_starttls_auto: false } },
    "per email" => { options: { enable_starttls: false } },
  }.each do |description, arguments|
    it "delivers without STARTTLS when it is turned off #{description}" do
      deliver(**arguments)

      expect(commands).to include("AUTH", "DATA")
    end
  end
end
