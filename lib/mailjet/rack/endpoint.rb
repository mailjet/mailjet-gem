require 'digest'
require 'active_support'
require 'active_support/security_utils'
require 'yajl'

module Mailjet
  module Rack
    # Rack middleware that receives Mailjet event callbacks.
    #
    #   use Mailjet::Rack::Endpoint, '/mailjet/callback' do |params|
    #     # ...
    #   end
    #
    # Pass username: and password: to answer 401 to calls that don't carry
    # the same HTTP Basic credentials. Mailjet sends them when the callback
    # URL contains them, e.g. https://user:secret@example.com/mailjet/callback
    class Endpoint
      OPTIONS = [:username, :password].freeze

      # options is a plain Hash rather than keyword arguments so it works
      # with every Rack and Rails middleware stack, whether or not it
      # forwards keywords.
      def initialize(app, path, options = {}, &block)
        unknown = options.keys - OPTIONS
        raise ArgumentError, "unknown option(s): #{unknown.join(', ')}" unless unknown.empty?

        @app = app
        @path = path
        @block = block
        @credentials = credential_digests(options) unless options.empty?
      end

      def call(env)
        return @app.call(env) unless env['PATH_INFO'] == @path && env['REQUEST_METHOD'] == 'POST'
        return unauthorized unless authorized?(env)

        # rack.input is optional in Rack 3, and an empty body parses to nil:
        # there is no event to pass on.
        input = env['rack.input']
        event = Yajl::Parser.parse(input.read) if input
        return bad_request if event.nil?

        @block.call(event)
        [200, { 'content-type' => 'text/html', 'content-length' => '0' }, []]
      end

      private

      # Raises rather than skipping the check when a value is missing, so an
      # unset environment variable can't leave the endpoint open.
      def credential_digests(options)
        username, password = options.values_at(:username, :password)
        unless [username, password].all? { |value| value.is_a?(String) && !value.strip.empty? }
          raise ArgumentError, 'username and password must both be non-blank strings'
        end
        # Basic credentials are split at the first colon
        raise ArgumentError, "username can't contain a colon" if username.include?(':')

        [digest(username), digest(password)]
      end

      def authorized?(env)
        return true unless @credentials

        # Parsed here because Rack::Auth::Basic needs the base64 gem in some
        # Rack versions, and Ruby 3.4 no longer bundles it.
        encoded = env['HTTP_AUTHORIZATION'].to_s[/\ABasic\s+(.+)\z/i, 1]
        return false if encoded.nil?

        username, password = encoded.unpack('m').first.split(':', 2)
        return false if password.nil?

        # Compare fixed-length digests so the time taken doesn't reveal how
        # much of either value matched, and always check both.
        username_ok = secure_compare(digest(username), @credentials[0])
        password_ok = secure_compare(digest(password), @credentials[1])
        username_ok & password_ok
      end

      # Rack::Utils.secure_compare is missing from the oldest Rack versions
      # the gem supports.
      def secure_compare(a, b)
        ActiveSupport::SecurityUtils.secure_compare(a, b)
      end

      def bad_request
        [400, { 'content-type' => 'text/plain', 'content-length' => '0' }, []]
      end

      def unauthorized
        [401, {
          'content-type' => 'text/plain',
          'content-length' => '0',
          'www-authenticate' => 'Basic realm="Mailjet"'
        }, []]
      end

      def digest(value)
        Digest::SHA256.hexdigest(value)
      end
    end
  end
end
