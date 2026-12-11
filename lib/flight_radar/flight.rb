# frozen_string_literal: true

module FlightRadar
  # One aircraft from the live feed (see {FlightRadar.flights}).
  #
  # Numbers are numbers and what Flightradar24 does not know is +nil+, so flights can be
  # compared, sorted and filtered:
  #
  #   FlightRadar.flights.reject(&:on_ground?).max_by(&:altitude)
  class Flight
    # @return [String] Flightradar24's identifier of the flight, for {FlightRadar.flight_details}.
    attr_reader :id
    # @return [String, nil] The aircraft's ICAO 24-bit address, in hexadecimal.
    attr_reader :icao_24bit
    # @return [Float, nil] Degrees north.
    attr_reader :latitude
    # @return [Float, nil] Degrees east.
    attr_reader :longitude
    # @return [Integer, nil] Degrees, 0-359.
    attr_reader :heading
    # @return [Integer, nil] Feet.
    attr_reader :altitude
    # @return [Integer, nil] Knots.
    attr_reader :ground_speed
    # @return [Integer, nil] Feet per minute; negative when descending.
    attr_reader :vertical_speed
    # @return [Integer, nil] Unix time of the position.
    attr_reader :time
    # @return [String, nil]
    attr_reader :squawk, :aircraft_code, :registration, :origin_airport_iata,
                :destination_airport_iata, :number, :callsign, :airline_icao

    # Where each value stands in a row of the feed.
    TEXT = { icao_24bit: 0, squawk: 6, aircraft_code: 8, registration: 9, origin_airport_iata: 11,
             destination_airport_iata: 12, number: 13, callsign: 16, airline_icao: 18 }.freeze
    NUMBERS = { latitude: [1, :to_f], longitude: [2, :to_f], heading: [3, :to_i], altitude: [4, :to_i],
                ground_speed: [5, :to_i], time: [10, :to_i], vertical_speed: [15, :to_i] }.freeze
    ON_GROUND = 14

    # @param flight_id [String] Flightradar24's identifier of the flight.
    # @param info [Array] The flight's row in the feed.
    def initialize(flight_id, info)
      @id = flight_id
      TEXT.each { |name, index| instance_variable_set(:"@#{name}", text(info[index])) }
      NUMBERS.each { |name, (index, convert)| instance_variable_set(:"@#{name}", info[index]&.public_send(convert)) }
      @on_ground = info[ON_GROUND].to_i == 1
    end

    # @return [Boolean]
    def on_ground?
      @on_ground
    end

    # @return [String, nil] The airline's IATA code, read from the flight number.
    def airline_iata
      number[0, 2] if number && number.length >= 2
    end

    # @return [String, nil] The altitude as pilots say it: "FL350" above 10,000 ft, "5000 ft" below.
    def flight_level
      return unless altitude

      altitude > 10_000 ? format('FL%03d', altitude / 100) : "#{altitude} ft"
    end

    # @return [String]
    def to_s
      "<(#{aircraft_code}) #{registration} - Altitude: #{altitude} " \
        "- Ground Speed: #{ground_speed} - Heading: #{heading}>"
    end

    private

    # The feed writes an empty string, and older answers "N/A", for what is not known.
    def text(value)
      value unless value.nil? || value == '' || value == 'N/A'
    end
  end
end
