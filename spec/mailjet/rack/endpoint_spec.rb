require 'spec_helper'
require 'rack/mock'
require 'rack/builder'
require 'rack/lint'

SAMPLE_MAILJET_PAYLOAD = "{\"event\":\"open\",\"time\":1331581827,\"email\":\"benoit.benezech+1634@gmail.com\",\"mj_campaign_id\":\"105881975\",\"mj_contact_id\":\"116408391\",\"customcampaign\":null,\"ip\":\"88.164.20.58\",\"geo\":\"FR\",\"agent\":\"Mozilla\\/5.0 (Macintosh; Intel Mac OS X 10_7_2) AppleWebKit\\/535.11 (KHTML, like Gecko) Chrome\\/17.0.963.79 Safari\\/535.11\"}"
SAMPLE_MAILJET_PARAMS = {"event"=>"open", "time"=>1331581827, "email"=>"benoit.benezech+1634@gmail.com", "mj_campaign_id"=>"105881975", "mj_contact_id"=>"116408391", "customcampaign"=>nil, "ip"=>"88.164.20.58", "geo"=>"FR", "agent"=>"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_2) AppleWebKit/535.11 (KHTML, like Gecko) Chrome/17.0.963.79 Safari/535.11"}


RSpec.describe Mailjet::Rack::Endpoint do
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
end
