module Mailjet
  class Campaigndraft_schedule
    include Mailjet::Resource
    self.action = "schedule"
    self.resource_path = "REST/campaigndraft/id/#{self.action}"
    self.public_operations = [:get, :post, :put, :delete]
    self.filters = []
    self.resourceprop = [:date]

    # the schedule is a singleton under its draft: GET .../campaigndraft/{id}/schedule,
    # without the id appended again as the default find does
    def self.find(id, job_id = nil, options = {})
      self.resource_path = create_action_resource_path(id)

      opts = define_options(options)
      response = connection(opts).get(default_headers)
      attributes = parse_api_json(response.body).first

      instanciate_from_api(attributes)
    rescue Mailjet::CommunicationError => e
      if e.code == 404
        nil
      else
        raise e
      end
    end
  end
end
