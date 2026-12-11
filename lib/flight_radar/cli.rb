# frozen_string_literal: true

require 'json'
require 'optparse'
require_relative '../flight_radar'

module FlightRadar
  # The +flight_radar+ command.
  class CLI
    BANNER = <<~TEXT
      Usage: flight_radar COMMAND [options]

        near LATITUDE LONGITUDE   flights around a point, nearest first
        flights                   flights, best narrowed with --zone or --airline
        search QUERY              flights, airports and airlines by name or code
        details FLIGHT_ID         everything about one flight, as JSON

    TEXT
    COMMANDS = %w[near flights search details].freeze
    COLUMNS = %w[CALLSIGN FLIGHT REG TYPE ROUTE ALTITUDE SPEED HDG].freeze
    OPTIONS = {
      radius: ['--radius KM', Float, 'near: kilometres around the point (50)'],
      zone: ['--zone NAME', 'flights: a zone such as europe or poland'],
      airline: ['--airline ICAO', 'only this airline, such as LOT'],
      limit: ['--limit N', Integer, 'at most this many flights from the service'],
      airborne: ['--airborne', 'leave out what is on the ground'],
      json: ['--json', 'print JSON instead of a table'],
      geojson: ['--geojson', 'print GeoJSON, for a map']
    }.freeze

    # Runs the command and answers its exit status: 0, 1 when the service failed, 2 when the command was wrong.
    #
    # @param argv [Array<String>]
    # @return [Integer]
    def self.run(argv, out: $stdout, err: $stderr)
      new(out, err).run(argv)
    end

    def initialize(out, err)
      @out = out
      @err = err
      @options = { radius: 50 }
    end

    def run(argv)
      # A leading space keeps OptionParser from reading a negative coordinate as an option.
      command, *arguments = parser.parse(argv.map { |argument| argument.match?(/\A-\d/) ? " #{argument}" : argument })
      raise ArgumentError, "unknown command: #{command}" unless COMMANDS.include?(command)

      send(command, *arguments)
      0
    rescue OptionParser::ParseError, ArgumentError, TypeError => e
      @err.puts e.message, '', parser
      2
    rescue Error => e
      @err.puts e.message
      1
    end

    private

    def parser
      @parser ||= OptionParser.new(BANNER) do |parser|
        OPTIONS.each { |name, definition| parser.on(*definition) { |value| @options[name] = value } }
      end
    end

    def filters
      @options.slice(:zone, :airline, :limit)
    end

    def near(latitude, longitude)
      point = [Float(latitude), Float(longitude)]
      print_flights(FlightRadar.flights_near(*point, radius: @options[:radius], **filters), point)
    end

    def flights
      print_flights(FlightRadar.flights(filters))
    end

    def search(query)
      FlightRadar.search(query).fetch('results', []).each do |result|
        @out.puts "#{result['type'].to_s.ljust(10)}#{result['id'].to_s.ljust(12)}#{result['label']}"
      end
    end

    def details(flight_id)
      @out.puts JSON.pretty_generate(FlightRadar.flight_details(flight_id))
    end

    def print_flights(flights, point = nil)
      flights = flights.reject(&:on_ground?) if @options[:airborne]
      return print_table(table(flights, point)) unless @options[:json] || @options[:geojson]

      @out.puts JSON.pretty_generate(@options[:geojson] ? FlightRadar.geojson(flights) : flights.map(&:to_h))
    end

    def table(flights, point)
      [COLUMNS + (point ? ['DISTANCE'] : [])] + flights.map { |flight| row(flight, point) }
    end

    def print_table(rows)
      widths = rows.transpose.map { |column| column.map(&:length).max }
      rows.each { |row| @out.puts row.zip(widths).map { |cell, width| cell.ljust(width) }.join('  ').rstrip }
    end

    def row(flight, point)
      cells = [flight.callsign, flight.number, flight.registration, flight.aircraft_code, route(flight),
               flight.flight_level, with_unit(flight.ground_speed, ' kt'), with_unit(flight.heading, '°')]
      cells << with_unit(flight.distance_to(*point).round, ' km') if point
      cells.map { |cell| cell || '-' }
    end

    def route(flight)
      airports = [flight.origin_airport_iata, flight.destination_airport_iata]
      airports.map { |airport| airport || '?' }.join('-') if airports.any?
    end

    def with_unit(value, unit)
      value && "#{value}#{unit}"
    end
  end
end
