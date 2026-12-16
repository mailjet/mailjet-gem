require "mailjet_spec_helper"
require "webmock/rspec"

RSpec.describe Mailjet::RetrieveErrosCsv, :vcr do
  it "returns the CSV of errors for a batch job", vcr: false do
    csv = "\"line\",\"error\"\n\"2\",\"Invalid email address\"\n"
    stub_request(:get, "https://api.mailjet.com/v3/DATA/BatchJob/1/CSVError/text:csv")
      .to_return(status: 200, body: csv, headers: { "Content-Type" => "text/csv" })

    response = Mailjet::RetrieveErrosCsv.find_by_id(1)
    expect(response.body).to eq csv
  end

  it "retruns error response" do
    expect { Mailjet::RetrieveErrosCsv.find_by_id(99999) }.to raise_error Mailjet::CommunicationError, /the server responded with status 404/
  end
end
