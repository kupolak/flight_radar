# frozen_string_literal: true

require 'csv'

module FlightRadar
  # The world's airports, from OurAirports (https://ourairports.com/data/, public domain).
  # Flightradar24 no longer publishes its own list.
  module Airports
    URL = 'https://davidmegginson.github.io/ourairports-data/airports.csv'

    module_function

    # @param csv [String] OurAirports' airports.csv.
    # @return [Array<Hash>] The open airports that have an IATA code.
    # @raise [FlightRadar::Error] when the text is not that list.
    def parse(csv)
      rows = CSV.parse(csv.dup.force_encoding(Encoding::UTF_8), headers: true)
      unless rows.headers.include?('iata_code')
        raise Error,
              'The airport list from OurAirports is not in the expected format'
      end

      rows.filter_map { |row| airport(row) unless row['iata_code'].to_s.empty? || row['type'] == 'closed' }
    rescue CSV::MalformedCSVError
      raise Error, 'The airport list from OurAirports is not in the expected format'
    end

    def airport(row)
      { 'name' => row['name'], 'iata' => row['iata_code'], 'icao' => row['icao_code'],
        'lat' => row['latitude_deg'].to_f, 'lon' => row['longitude_deg'].to_f, 'alt' => row['elevation_ft']&.to_i,
        'country' => row['iso_country'], 'city' => row['municipality'] }
    end
  end
end
