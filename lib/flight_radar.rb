# frozen_string_literal: true

require_relative 'flight_radar/version'
require_relative 'flight_radar/core'
require_relative 'flight_radar/request'
require_relative 'flight_radar/geo'
require_relative 'flight_radar/airports'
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

  # How long, in seconds, {airlines} and {zones} are remembered; they seldom change.
  CACHE_TTL = 3600

  @cache = {}

  # Forgets the remembered {airlines} and {zones}, so the next call asks Flightradar24 again.
  def clear_cache
    FlightRadar.instance_variable_get(:@cache).clear
  end

  # Retrieves a list of airlines. Remembered for {CACHE_TTL} seconds.
  #
  # @return [Array] An array containing information about airlines.
  def airlines
    cached(:airlines) { Request.new(Core::AIRLINES_DATA_URL).content['rows'] }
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

  # Lists the world's airports that have an IATA code: name, codes, position (+lat+, +lon+ in degrees,
  # +alt+ in feet), country (ISO code) and city. The list comes from OurAirports, since Flightradar24
  # no longer publishes one; it is about 12 MB, read once and remembered for {CACHE_TTL} seconds.
  #
  # @return [Array<Hash>]
  def airports
    cached(:airports) { Airports.parse(Request.new(Airports::URL).body) }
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
  # @param params [Hash] (optional) Parameters for filtering flights, such as +airline:+ (ICAO code),
  #   +zone:+ (a name from {zones}, such as "europe" or "poland") and +bounds:+ (see {bounds});
  #   any key of {config} can be overridden for one call.
  # @raise [ArgumentError] when the zone is not one of {zones}.
  # @return [Array] An array containing Flight objects.
  def flights(params = {})
    params = params.compact
    params[:bounds] = bounds(zone(params.delete(:zone))) if params[:zone]
    response = Request.new(Core::REAL_TIME_FLIGHT_TRACKER_DATA_URL, config.merge(params)).content

    response.except('full_count', 'version', 'stats').map { |flight_id, info| Flight.new(flight_id, info) }
  end

  # Retrieves the flights within a distance of a point, nearest first.
  #
  # @param latitude [Numeric] Degrees north.
  # @param longitude [Numeric] Degrees east.
  # @param radius [Numeric] Kilometres along the ground.
  # @param params [Hash] (optional) As for {flights}.
  # @return [Array<Flight>]
  def flights_near(latitude, longitude, radius: 50, **params)
    flights(**params, bounds: Geo.box(latitude, longitude, radius))
      .select { |flight| flight.distance_to(latitude, longitude)&.<=(radius) }
      .sort_by { |flight| flight.distance_to(latitude, longitude) }
  end

  # Follows a flight: yields its details now and then again every +every+ seconds, until
  # Flightradar24 no longer reports it live (it has landed) or the block answers +:stop+.
  #
  #   FlightRadar.track(flight.id, every: 30) { |details| p details['trail'].first }
  #
  # @param flight_id [String] The ID of the flight.
  # @param every [Numeric] Seconds between two requests.
  # @yieldparam details [Hash] As {flight_details} answers.
  # @return [Hash] The last details read.
  def track(flight_id, every: 10)
    loop do
      details = flight_details(flight_id)
      return details if yield(details) == :stop || !details.dig('status', 'live')

      sleep(every)
    end
  end

  # Turns flights into a GeoJSON FeatureCollection, ready for a map; flights without a position are left out.
  #
  # @param flights [Array<Flight>]
  # @return [Hash]
  def geojson(flights)
    { type: 'FeatureCollection', features: flights.filter_map(&:to_geojson) }
  end

  # Retrieves information about flight tracking zones. Remembered for {CACHE_TTL} seconds.
  #
  # @return [Hash] A hash containing information about flight tracking zones.
  def zones
    cached(:zones) { Request.new(Core::ZONES_DATA_URL).content.except('version') }
  end

  # Finds a zone or a subzone by name.
  #
  # @param name [String, Symbol] Such as "europe" or "poland".
  # @return [Hash] The zone, for {bounds}.
  # @raise [ArgumentError] when there is no such zone.
  def zone(name, among = zones)
    among.each do |key, value|
      next unless value.is_a?(Hash)
      return value if key == name.to_s

      found = value['subzones'] && zone(name, value['subzones']) { nil }
      return found if found
    end
    block_given? ? yield : raise(ArgumentError, "Flightradar24 has no zone called #{name.inspect}")
  end

  # Answers what the block read last, and runs it again once that is older than {CACHE_TTL}.
  def cached(key)
    cache = FlightRadar.instance_variable_get(:@cache)
    value, read_at = cache[key]
    return value if read_at && Time.now - read_at < CACHE_TTL

    yield.tap { |fresh| cache[key] = [fresh, Time.now] }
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

  private_class_method :cached
end
