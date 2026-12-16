require "mailjet_spec_helper"
require "webmock/rspec"

RSpec.describe Mailjet::Template_detailcontent do
  describe ".find" do
    before { Mailjet.config.api_version = "v3" }

    it "returns correct content", :vcr do
      content = Mailjet::Template_detailcontent.find(1715745)
      attrs = content.attributes

      expect(attrs["html_part"]).to eq "Hello"
      expect(attrs["headers"]).to eq({
        "From" => "pilot@example.com",
        "Subject" => "Your email flight plan!"
      })
    end

    it "returns nil when template not found", :vcr do
      content = Mailjet::Template_detailcontent.find(123)

      expect(content).to be_nil
    end
  end

  describe "#update_attributes" do
    before { Mailjet.config.api_version = "v3" }

    it "sends PUT to the template's detail content", :vcr do
      content = Mailjet::Template_detailcontent.find(1715745)

      expect(content.update_attributes(html_part: "<p>Updated</p>", text_part: "Updated")).to be true
      expect(WebMock).to have_requested(:put, "https://api.mailjet.com/v3/REST/template/1715745/detailcontent")
        .with(body: {
          "Text-part" => "Updated",
          "Html-part" => "<p>Updated</p>",
          "Headers" => { "From" => "pilot@example.com", "Subject" => "Your email flight plan!" }
        })
    end

    it "sends MJML content under its API name" do
      url = "https://api.mailjet.com/v3/REST/template/1715745/detailcontent"
      json = { "Content-Type" => "application/json" }
      stub_request(:get, url)
        .to_return(status: 200, headers: json, body: '{"Count":1,"Data":[{"Html-part":"Hello"}],"Total":1}')
      stub_request(:put, url)
        .to_return(status: 200, headers: json, body: '{"Count":1,"Data":[{"MJMLContent":"<mjml></mjml>","Html-part":"Hello"}],"Total":1}')

      Mailjet::Template_detailcontent.find(1715745).update_attributes(mjml_content: "<mjml></mjml>")

      expect(WebMock).to have_requested(:put, url)
        .with(body: { "MJMLContent" => "<mjml></mjml>", "Html-part" => "Hello" })
    end
  end
end
