require 'digest'
require 'rack/auth/basic'
require 'rack/utils'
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

        username = options[:username]
        password = options[:password]
        if username.nil? != password.nil?
          raise ArgumentError, 'username and password must be set together'
        end

        @app = app
        @path = path
        @block = block
        @credentials = [digest(username), digest(password)] unless username.nil?
      end

      def call(env)
        return @app.call(env) unless env['PATH_INFO'] == @path && env['REQUEST_METHOD'] == 'POST'
        return unauthorized unless authorized?(env)

        input = env['rack.input']
        @block.call(Yajl::Parser.parse(input ? input.read : ''))
        [200, { 'content-type' => 'text/html', 'content-length' => '0' }, []]
      end

      private

      def authorized?(env)
        return true unless @credentials

        auth = ::Rack::Auth::Basic::Request.new(env)
        return false unless auth.provided? && auth.basic?

        username, password = auth.credentials
        return false if password.nil?

        # Compare fixed-length digests so the time taken doesn't reveal how
        # much of either value matched, and always check both.
        username_ok = ::Rack::Utils.secure_compare(digest(username), @credentials[0])
        password_ok = ::Rack::Utils.secure_compare(digest(password), @credentials[1])
        username_ok & password_ok
      end

      def unauthorized
        [401, {
          'content-type' => 'text/plain',
          'content-length' => '0',
          'www-authenticate' => 'Basic realm="Mailjet"'
        }, []]
      end

      def digest(value)
        Digest::SHA256.hexdigest(value.to_s)
      end
    end
  end
end
