require "mailjet_spec_helper"
require "webmock/rspec"

RSpec.describe Mailjet::Campaigndraft_schedule do
  let(:url) { "https://api.mailjet.com/v3/REST/campaigndraft/15068571/schedule" }

  before { Mailjet.config.api_version = "v3" }

  describe ".find" do
    # a draft that was never scheduled has the epoch as its date
    it "returns the schedule of the draft", :vcr do
      schedule = Mailjet::Campaigndraft_schedule.find(15068571)

      expect(WebMock).to have_requested(:get, url)
      expect(schedule.status).to eq "draft"
      expect(schedule.date).to eq DateTime.new(1970, 1, 1)
    end
  end

  describe "#update_attributes" do
    it "sends PUT with the new date to the draft's schedule" do
      json = { "Content-Type" => "application/json" }
      stub_request(:get, url)
        .to_return(status: 200, headers: json, body: '{"Count":1,"Data":[{"Date":"2027-01-15T10:00:00Z"}],"Total":1}')
      stub_request(:put, url)
        .to_return(status: 200, headers: json, body: '{"Count":1,"Data":[{"Date":"2027-02-15T10:00:00Z"}],"Total":1}')

      schedule = Mailjet::Campaigndraft_schedule.find(15068571)

      expect(schedule.update_attributes(date: "2027-02-15T10:00:00Z")).to be true
      expect(WebMock).to have_requested(:put, url).with(body: { "Date" => "2027-02-15T10:00:00Z" })
    end
  end
end
