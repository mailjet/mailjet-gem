require 'spec_helper'
require 'rack/mock'
require 'rack/builder'
require 'rack/lint'

SAMPLE_MAILJET_PAYLOAD = "{\"event\":\"open\",\"time\":1331581827,\"email\":\"benoit.benezech+1634@gmail.com\",\"mj_campaign_id\":\"105881975\",\"mj_contact_id\":\"116408391\",\"customcampaign\":null,\"ip\":\"88.164.20.58\",\"geo\":\"FR\",\"agent\":\"Mozilla\\/5.0 (Macintosh; Intel Mac OS X 10_7_2) AppleWebKit\\/535.11 (KHTML, like Gecko) Chrome\\/17.0.963.79 Safari\\/535.11\"}"
SAMPLE_MAILJET_PARAMS = {"event"=>"open", "time"=>1331581827, "email"=>"benoit.benezech+1634@gmail.com", "mj_campaign_id"=>"105881975", "mj_contact_id"=>"116408391", "customcampaign"=>nil, "ip"=>"88.164.20.58", "geo"=>"FR", "agent"=>"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_2) AppleWebKit/535.11 (KHTML, like Gecko) Chrome/17.0.963.79 Safari/535.11"}


RSpec.describe Mailjet::Rack::Endpoint do
  let(:received) { [] }

  def build_app(options = {})
    received = self.received
    Rack::Builder.new do
      use Rack::Lint
      use Mailjet::Rack::Endpoint, '/callback', options do |params|
        received << params
      end
      run lambda { |env|
        [200, {'content-type' => 'text/plain'}, ['passed through your endpoint, haha']]
      }
    end
  end

  # Array#pack rather than the base64 gem, which Ruby 3.4 no longer bundles
  def basic_auth(credentials)
    { 'HTTP_AUTHORIZATION' => "Basic #{[credentials].pack('m0')}" }
  end

  def post(app, env = {})
    Rack::MockRequest.new(app).post('/callback', env.merge(:input => SAMPLE_MAILJET_PAYLOAD))
  end

  it "should decipher Mailjet's posted events and pass them to the block" do
    user_class_mock = double('user_class_mock')
    allow(user_class_mock).to receive(:find).with("benoit.benezech+1634@gmail.com").and_return(true)

    app = Rack::Builder.new do
      use Rack::Lint
      use Mailjet::Rack::Endpoint, '/callback' do |params|
        user_class_mock.find(params['email'])
      end
      run lambda { |env|
        [200, {'content-type' => 'text/plain'}, ['passed through your endpoint, haha']]
      }
    end

    response = Rack::MockRequest.new(app).get('/not_callback')
    expect(response.body).to eq('passed through your endpoint, haha')

    expect(user_class_mock).not_to have_received(:find)

    response = Rack::MockRequest.new(app).post('/callback', :input => SAMPLE_MAILJET_PAYLOAD)
    expect(response.status).to eq(200)
    expect(response.body).to eq('')
    expect(user_class_mock).to have_received(:find).with("benoit.benezech+1634@gmail.com").once
  end

  it 'passes requests other than POST on the configured path to the app' do
    response = Rack::MockRequest.new(build_app).get('/callback')

    expect(response.status).to eq(200)
    expect(response.body).to eq('passed through your endpoint, haha')
    expect(received).to be_empty
  end

  context 'without credentials' do
    it 'accepts calls with or without an Authorization header' do
      app = build_app

      expect(post(app).status).to eq(200)
      expect(post(app, basic_auth('any:thing')).status).to eq(200)
      expect(received).to eq([SAMPLE_MAILJET_PARAMS, SAMPLE_MAILJET_PARAMS])
    end
  end

  context 'with credentials' do
    let(:app) { build_app(username: 'mailjet', password: 's3cret') }

    it 'passes the event to the block when the credentials match' do
      response = post(app, basic_auth('mailjet:s3cret'))

      expect(response.status).to eq(200)
      expect(response.body).to eq('')
      expect(received).to eq([SAMPLE_MAILJET_PARAMS])
    end

    {
      'missing' => {},
      'a wrong password' => { 'HTTP_AUTHORIZATION' => "Basic #{['mailjet:wrong'].pack('m0')}" },
      'a wrong username' => { 'HTTP_AUTHORIZATION' => "Basic #{['other:s3cret'].pack('m0')}" },
      'blank' => { 'HTTP_AUTHORIZATION' => "Basic #{[':'].pack('m0')}" },
      'an empty Basic header' => { 'HTTP_AUTHORIZATION' => 'Basic' },
      'without a password' => { 'HTTP_AUTHORIZATION' => "Basic #{['mailjet'].pack('m0')}" },
      'not Basic' => { 'HTTP_AUTHORIZATION' => 'Bearer s3cret' }
    }.each do |description, env|
      it "answers 401 and skips the block when the credentials are #{description}" do
        response = post(app, env)

        expect(response.status).to eq(401)
        expect(response.headers['www-authenticate']).to eq('Basic realm="Mailjet"')
        expect(received).to be_empty
      end
    end

    it 'accepts any case for the scheme and colons in the password' do
      app = build_app(username: 'mailjet', password: 's3:cret')
      header = { 'HTTP_AUTHORIZATION' => "basic #{['mailjet:s3:cret'].pack('m0')}" }

      expect(post(app, header).status).to eq(200)
      expect(received).to eq([SAMPLE_MAILJET_PARAMS])
    end

    it 'still passes other paths to the app' do
      response = Rack::MockRequest.new(app).get('/not_callback')

      expect(response.status).to eq(200)
      expect(response.body).to eq('passed through your endpoint, haha')
    end
  end

  it 'answers 400 without calling the block when the body is empty' do
    response = Rack::MockRequest.new(build_app).post('/callback', :input => '')

    expect(response.status).to eq(400)
    expect(received).to be_empty
  end

  # Called directly because Rack::Lint on Rack 2 requires rack.input
  it 'answers 400 without calling the block when there is no rack.input' do
    endpoint = described_class.new(nil, '/callback') { |params| received << params }
    status, = endpoint.call('REQUEST_METHOD' => 'POST', 'PATH_INFO' => '/callback')

    expect(status).to eq(400)
    expect(received).to be_empty
  end

  [
    { username: 'mailjet' },
    { password: 's3cret' },
    { username: nil, password: nil },
    { username: 'mailjet', password: nil },
    { username: '', password: '' },
    { username: 'mailjet', password: '' },
    { username: '', password: 's3cret' },
    { username: ' ', password: "\n" },
    { username: :mailjet, password: 12345 }
  ].each do |options|
    it "rejects the credentials #{options}" do
      expect { described_class.new(nil, '/callback', options) }
        .to raise_error(ArgumentError, /non-blank strings/)
    end
  end

  it 'rejects a username with a colon' do
    expect { described_class.new(nil, '/callback', username: 'mail:jet', password: 's3cret') }
      .to raise_error(ArgumentError, /colon/)
  end

  it 'rejects unknown options' do
    expect { described_class.new(nil, '/callback', user: 'mailjet') }
      .to raise_error(ArgumentError, /unknown option/)
  end
end
