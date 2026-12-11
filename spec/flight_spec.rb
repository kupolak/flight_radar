# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FlightRadar::Flight do
  # A row as the feed sends it.
  let(:row) do
    ['4D235C', 35.70, 17.48, 101, 37_000, 453, '2041', 'F-LMML1', 'B738', '9H-QAA',
     1_796_950_857, 'MLA', 'WAW', 'FR1234', 0, -640, 'RYR1234', 0, 'RYR']
  end
  let(:flight) { described_class.new('42ecfade', row) }

  it 'reads the row into numbers and text' do
    expect(flight).to have_attributes(
      id: '42ecfade', icao_24bit: '4D235C', latitude: 35.70, longitude: 17.48, heading: 101,
      altitude: 37_000, ground_speed: 453, squawk: '2041', aircraft_code: 'B738', registration: '9H-QAA',
      time: 1_796_950_857, origin_airport_iata: 'MLA', destination_airport_iata: 'WAW', number: 'FR1234',
      vertical_speed: -640, callsign: 'RYR1234', airline_icao: 'RYR', airline_iata: 'FR', on_ground?: false
    )
  end

  it 'answers nil for what the feed leaves empty' do
    unknown = described_class.new('1',
                                  ['33FD6A', 42.72, 31.76, 92, 59_100, 392, '', 'T-MLAT1', '', 'N/A', 1, '', '', '', 1])

    expect(unknown).to have_attributes(
      squawk: nil, aircraft_code: nil, registration: nil, number: nil, airline_iata: nil,
      origin_airport_iata: nil, vertical_speed: nil, callsign: nil, airline_icao: nil, on_ground?: true
    )
  end

  it 'words the altitude as a flight level above 10,000 ft' do
    level = ->(altitude) { described_class.new('1', [nil, nil, nil, nil, altitude]).flight_level }

    expect([level.call(37_000), level.call(10_500), level.call(10_000), level.call(0), level.call(nil)])
      .to eq(['FL370', 'FL105', '10000 ft', '0 ft', nil])
  end

  it 'can be sorted by its numbers' do
    low = described_class.new('low', row.dup.tap { |r| r[4] = 2_000 })

    expect([flight, low].min_by(&:altitude).id).to eq('low')
  end

  it 'describes itself' do
    expect(flight.to_s).to eq('<(B738) 9H-QAA - Altitude: 37000 - Ground Speed: 453 - Heading: 101>')
  end
end
