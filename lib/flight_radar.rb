# frozen_string_literal: true

require_relative 'flight_radar/version'
require_relative 'flight_radar/core'
require_relative 'flight_radar/request'
require_relative 'flight_radar/flight'

# Reads flight, airport and airline data from Flightradar24.
#
# Every method that asks Flightradar24 raises {FlightRadar::Error} when the service
# cannot be reached or does not answer with data.
module FlightRadar
  module_function

  # The parameters sent with every {flights} request.
  @config = {
    faa: '1',
    satellite: '1',
    mlat: '1',
    flarm: '1',
    adsb: '1',
    gnd: '1',
    air: '1',
    vehicles: '1',
    estimated: '1',
    maxage: '14400',
    gliders: '1',
    stats: '1',
    limit: '5000'
  }

  # The parameters sent with every {flights} request. Change it to change the defaults:
  #
  #   FlightRadar.config[:gnd] = '0'   # leave out aircraft on the ground
  #
  # @return [Hash]
  def config
    FlightRadar.instance_variable_get(:@config)
  end

  # Retrieves a list of airlines.
  #
  # @return [Array] An array containing information about airlines.
  def airlines
    Request.new(Core::AIRLINES_DATA_URL).content['rows']
  end

  # Retrieves airline logos based on IATA and ICAO codes.
  #
  # @param iata [String] The IATA code of the airline.
  # @param icao [String] The ICAO code of the airline.
  # @return [Array<String>] The URLs of the logos that exist.
  def airline_logo(iata, icao)
    first_logo_url = "#{Core::AIRLINE_LOGO_URL}#{iata}_#{icao}.png"
    second_logo_url = "#{Core::ALTERNATIVE_AIRLINE_LOGO_URL}#{icao}_logo0.png"

    [first_logo_url, second_logo_url].select { |url| Request.new(url).success? }
  end

  # Retrieves traffic statistics for a specific airport.
  #
  # @param code [String] The code of the airport.
  # @return [Hash] A hash containing traffic statistics for the specified airport.
  def airport(code)
    Request.new(Core::AIRPORT_DATA_URL, airport: code).content
  end

  # Retrieves a list of airports.
  #
  # @return [Array] An array containing information about airports.
  def airports
    Request.new(Core::AIRPORTS_DATA_URL).content['rows']
  end

  # Converts zone information into bounds string.
  #
  # @param zone [Hash] A hash containing zone information.
  # @return [String] A string containing bounds information.
  def bounds(zone)
    "#{zone['tl_y']},#{zone['br_y']},#{zone['tl_x']},#{zone['br_x']}"
  end

  # Retrieves the URL of a country flag based on the country name.
  #
  # @param country [String] The name of the country.
  # @return [String] The URL of the country flag.
  def country_flag(country)
    "#{Core::COUNTRY_FLAG_URL}#{country.downcase.gsub(' ', '-')}.gif"
  end

  # Retrieves detailed information about a specific flight.
  #
  # @param flight_id [String] The ID of the flight.
  # @return [Hash] A hash containing detailed information about the specified flight.
  def flight_details(flight_id)
    Request.new(Core::FLIGHT_DATA_URL, flight: flight_id).content
  end

  # Retrieves a list of flights based on specified parameters.
  #
  # @param params [Hash] (optional) Parameters for filtering flights, such as +airline:+ (ICAO code)
  #   and +bounds:+ (see {bounds}); any key of {config} can be overridden for one call.
  # @return [Array] An array containing Flight objects.
  def flights(params = {})
    response = Request.new(Core::REAL_TIME_FLIGHT_TRACKER_DATA_URL, config.merge(params.compact)).content

    response.except('full_count', 'version', 'stats').map { |flight_id, info| Flight.new(flight_id, info) }
  end

  # Retrieves information about flight tracking zones.
  #
  # @return [Hash] A hash containing information about flight tracking zones.
  def zones
    Request.new(Core::ZONES_DATA_URL).content.except('version')
  end

  # Searches for flights, airports, and airlines.
  #
  # @param query [String] The search query (e.g., flight number, airport code, airline name).
  # @param limit [Integer] (optional) Maximum number of results to return (default: 50).
  # @return [Hash] A hash containing search results grouped by type.
  def search(query, limit = 50)
    Request.new(Core::SEARCH_DATA_URL, query:, limit:).content
  end

  # Retrieves a list of the most tracked flights.
  #
  # @return [Hash] A hash containing information about the most tracked flights.
  def most_tracked
    Request.new(Core::MOST_TRACKED_URL).content
  end
end
