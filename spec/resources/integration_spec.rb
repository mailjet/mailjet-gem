require "mailjet_spec_helper"
require "webmock/rspec"

describe "Mailjet API Resource" do
  subject do
    class Mailjet::Contactlist
      include Mailjet::Resource
      self.resource_path = "REST/contactslist"
      self.public_operations = [:get, :post, :put, :delete]
      self.resourceprop = [:address, :created_at, :id, :is_deleted, :name, :subscriber_count]
    end

    Mailjet::Contactlist
  end

  let(:subject_id) { 38778 }

  it "retrieves all contact lists", :vcr do
    lists = subject.all(limit: 0)
    expect(lists.size).to eq 2
  end

  it "creates new contact lists", :vcr do
    list = subject.create(name: "Test List")
    expect(list.persisted?).to be_truthy
  end

  it "it retrieves lists by id", :vcr do
    list = subject.find(subject_id)
    expect(list.name).to eq "Test List"
  end

  it "updates list fields" do
    list_url = "https://api.mailjet.com/v3/REST/contactslist/#{subject_id}"
    list_json = lambda do |name|
      %({ "Count" : 1, "Data" : [{ "Address" : "twkgdlfxg", "CreatedAt" : "2020-11-06T13:38:49Z", "ID" : #{subject_id}, "IsDeleted" : false, "Name" : "#{name}", "SubscriberCount" : 0 }], "Total" : 1 })
    end
    json_headers = { "Content-Type" => "application/json" }

    stub_request(:get, list_url).to_return(
      { status: 200, body: list_json.call("Test List"), headers: json_headers },
      { status: 200, body: list_json.call("Test List Updated"), headers: json_headers }
    )
    update = stub_request(:put, list_url)
      .with(body: hash_including("Name" => "Test List Updated"))
      .to_return(status: 200, body: list_json.call("Test List Updated"), headers: json_headers)

    list = subject.find(subject_id)
    list.update_attributes(name: "Test List Updated")

    list = subject.find(subject_id)
    expect(list.name).to eq "Test List Updated"
    expect(update).to have_been_requested.once
  end

  it "deletes list fields", :vcr do
    list = subject.find(subject_id)
    list.delete

    list = subject.find(subject_id)
    expect(list.is_deleted).to be_truthy
  end

  context "the resource path does not exist" do
    before(:each) do
      subject.resource_path = "wrongresourcepath"
    end

    it "raises an error", :vcr do
      expect { subject.all(limit: 0) }.to raise_error Mailjet::CommunicationError, /the server responded with status 500/
    end
  end

  context "API responds with non JSON content type" do
    before { Mailjet.config.api_version = "v3.1" }

    it "raises an error", :vcr do
      expect { subject.all }.to raise_error Mailjet::CommunicationError,  /the server responded with status 404/
    end
  end
end
