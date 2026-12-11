# frozen_string_literal: true

require 'httparty'

module FlightRadar
  # Raised when Flightradar24 cannot be reached or does not answer with the data asked for.
  class Error < StandardError; end

  # One GET request to Flightradar24.
  #
  # No browser headers are sent: Flightradar24 turns requests that imitate a browser away
  # and answers plain ones.
  class Request
    # Seconds to wait for a connection and for the answer.
    TIMEOUT = 15

    # @param url [String] The URL without a query string.
    # @param params [Hash] The query parameters; they are URL-encoded here.
    # @raise [FlightRadar::Error] when the server cannot be reached.
    def initialize(url, params = {})
      @url = url
      @response = HTTParty.get(url, query: params.empty? ? nil : params, timeout: TIMEOUT)
    rescue HTTParty::Error, SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError => e
      raise Error, "Flightradar24 could not be reached (#{@url}): #{e.message}"
    end

    # @return [Hash, Array] The parsed JSON of the answer.
    # @raise [FlightRadar::Error] when the answer is an error or is not JSON.
    def content
      raise Error, "Flightradar24 answered #{status_code} (#{@url})" unless success?

      parsed = @response.parsed_response
      return parsed if parsed.is_a?(Hash) || parsed.is_a?(Array)

      raise Error, "Flightradar24 did not answer with JSON (#{@url})"
    rescue JSON::ParserError
      raise Error, "Flightradar24 did not answer with JSON (#{@url})"
    end

    # @return [String] The content type of the answer.
    def content_type
      @response.content_type
    end

    # @return [Integer] The HTTP status of the answer.
    def status_code
      @response.code
    end

    # @return [Boolean] Whether the status is in the 200s.
    def success?
      (200..299).cover?(status_code)
    end
  end
end
