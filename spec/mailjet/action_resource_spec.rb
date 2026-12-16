require "mailjet_spec_helper"
require "webmock/rspec"

# Action classes, such as Campaigndraft_schedule, have the record's ID in the
# middle of their URL. These specs check that each call builds its own URL
# and leaves the class's resource_path alone, since every thread shares it.
RSpec.describe "Action resources", vcr: false do
  before { Mailjet.config.api_version = "v3" }

  let(:base) { "https://api.mailjet.com/v3" }

  def stub_json(method, path, data = [{}])
    stub_request(method, "#{base}/#{path}")
      .to_return(status: 200, body: Yajl::Encoder.encode("Count" => data.size, "Data" => data, "Total" => data.size),
                 headers: { "Content-Type" => "application/json" })
  end

  describe ".find" do
    it "requests /{resource}/{id}/{action}" do
      request = stub_json(:get, "REST/campaigndraft/15/schedule", [{ "Status" => "programmed" }])

      draft = Mailjet::Campaigndraft_schedule.find(15)

      expect(request).to have_been_requested.once
      expect(draft.status).to eq "programmed"
    end

    it "adds the job ID after the action" do
      request = stub_json(:get, "REST/contactslist/15/managemanycontacts/7", [{ "Status" => "Completed" }])

      Mailjet::Contactslist_managemanycontacts.find(15, 7)

      expect(request).to have_been_requested.once
    end

    it "adds the job ID once to Contact_managemanycontacts" do
      request = stub_json(:get, "REST/contact/managemanycontacts/7", [{ "Status" => "Completed" }])

      Mailjet::Contact_managemanycontacts.find(7)

      expect(request).to have_been_requested.once
    end

    it "requests /campaigndraft/{id}/detailcontent from Campaigndraft_detailcontent" do
      request = stub_json(:get, "REST/campaigndraft/15/detailcontent", [{ "Text-part" => "Hi" }])

      contents = Mailjet::Campaigndraft_detailcontent.find(15)

      expect(request).to have_been_requested.once
      expect(contents.size).to eq 1
    end

    it "leaves resource_path unchanged" do
      stub_json(:get, "REST/campaigndraft/15/schedule")
      stub_json(:get, "REST/campaigndraft/15/detailcontent")
      stub_json(:get, "REST/template/15/detailcontent")
      stub_json(:get, "REST/contact/15/getcontactslists")

      Mailjet::Campaigndraft_schedule.find(15)
      Mailjet::Campaigndraft_detailcontent.find(15)
      Mailjet::Template_detailcontent.find(15)
      Mailjet::Contact_getcontactslists.find(15)

      expect(Mailjet::Campaigndraft_schedule.resource_path).to eq "REST/campaigndraft/id/schedule"
      expect(Mailjet::Campaigndraft_detailcontent.resource_path).to eq "REST/campaigndraft/id/detailcontent"
      expect(Mailjet::Template_detailcontent.resource_path).to eq "REST/template/id/detailcontent"
      expect(Mailjet::Contact_getcontactslists.resource_path).to eq "REST/contact/id/getcontactslists"
    end
  end

  describe "#save on a found record" do
    it "sends the update to the URL the record was found at" do
      stub_json(:get, "REST/template/111/detailcontent", [{ "Html-part" => "first" }])
      stub_json(:get, "REST/template/222/detailcontent", [{ "Html-part" => "second" }])
      update = stub_json(:put, "REST/template/111/detailcontent", [{ "Html-part" => "changed" }])
      # PUT on this resource arrives separately; allow it here to test the URL
      allow(Mailjet::Template_detailcontent).to receive(:public_operations).and_return([:get, :post, :put])
      allow(Mailjet::Template_detailcontent).to receive(:resourceprop).and_return([:html_part])

      first = Mailjet::Template_detailcontent.find(111)
      Mailjet::Template_detailcontent.find(222)
      first.update_attributes(html_part: "changed")

      expect(update).to have_been_requested.once
    end
  end

  describe ".create" do
    it "posts to the ID's action URL" do
      request = stub_json(:post, "REST/contactslist/15/managecontact", [{ "ContactID" => 3 }])

      Mailjet::Contactslist_managecontact.create(id: 15, email: "user@example.com", action: "addnoforce")

      expect(request).to have_been_requested.once
      expect(Mailjet::Contactslist_managecontact.resource_path).to eq "REST/contactslist/id/managecontact"
    end
  end

  describe ".delete" do
    it "requests /{resource}/{id}/{action} without a second ID" do
      request = stub_request(:delete, "#{base}/REST/campaigndraft/15/schedule").to_return(status: 204)

      Mailjet::Campaigndraft_schedule.delete(15)

      expect(request).to have_been_requested.once
      expect(Mailjet::Campaigndraft_schedule.resource_path).to eq "REST/campaigndraft/id/schedule"
    end
  end

  describe ".send_data" do
    it "posts to the ID's data URL" do
      request = stub_request(:post, "#{base}/DATA/contactslist/15/CSVData/text:plain")
        .to_return(status: 200, body: '{"ID": 2}')

      expect(Mailjet::ContactslistCsv.send_data(15, "email\nuser@example.com\n")).to eq 2
      expect(request).to have_been_requested.once
      expect(Mailjet::ContactslistCsv.resource_path).to eq "DATA/contactslist/id/CSVData/text:plain"
    end
  end

  describe "concurrent calls" do
    # Holds each thread at the point where it builds its connection until the
    # other thread gets there too, so both calls are in flight at once.
    def hold_until_both_build_connections(klass)
      waiting = 0
      lock = Mutex.new

      allow(klass).to receive(:default_connection).and_wrap_original do |original, *args|
        lock.synchronize { waiting += 1 }
        deadline = Time.now + 2
        Thread.pass until lock.synchronize { waiting >= 2 } || Time.now > deadline
        original.call(*args)
      end
    end

    it "sends each find to its own record's URL" do
      first = stub_json(:get, "REST/campaigndraft/1/schedule", [{ "Status" => "first" }])
      second = stub_json(:get, "REST/campaigndraft/2/schedule", [{ "Status" => "second" }])
      hold_until_both_build_connections(Mailjet::Campaigndraft_schedule)

      threads = [1, 2].map { |id| Thread.new { Mailjet::Campaigndraft_schedule.find(id) } }
      results = threads.map(&:value)

      expect(results.map(&:status)).to eq %w[first second]
      expect(first).to have_been_requested.once
      expect(second).to have_been_requested.once
      expect(Mailjet::Campaigndraft_schedule.resource_path).to eq "REST/campaigndraft/id/schedule"
    end

    it "sends each create to its own record's URL" do
      first = stub_json(:post, "REST/contactslist/1/managecontact", [{ "ContactID" => 1 }])
      second = stub_json(:post, "REST/contactslist/2/managecontact", [{ "ContactID" => 2 }])
      hold_until_both_build_connections(Mailjet::Contactslist_managecontact)

      threads = [1, 2].map do |id|
        Thread.new { Mailjet::Contactslist_managecontact.create(id: id, email: "user#{id}@example.com", action: "addnoforce") }
      end
      threads.each(&:join)

      expect(first).to have_been_requested.once
      expect(second).to have_been_requested.once
    end
  end
end
