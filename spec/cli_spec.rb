# frozen_string_literal: true

require 'spec_helper'
require 'flight_radar/cli'
require 'stringio'

RSpec.describe FlightRadar::CLI do
  let(:out) { StringIO.new }
  let(:err) { StringIO.new }
  let(:feed) do
    { 'a' => ['4D235C', -33.90, 151.20, 101, 37_000, 453, '2041', '', 'B738', 'VH-VZA',
              1, 'SYD', 'MEL', 'QF401', 0, 0, 'QFA401', 0, 'QFA'],
      'b' => ['7C0000', -33.80, 151.20, 5, 900, 60, '', '', '', '', 1, '', '', '', 0, 0, '', 0, ''] }
  end

  def run(*argv)
    described_class.run(argv, out:, err:)
  end

  def serve(feed, query = {})
    stub_request(:get, FlightRadar::Core::REAL_TIME_FLIGHT_TRACKER_DATA_URL)
      .with(query: hash_including(query))
      .to_return(body: JSON.generate(feed), headers: { 'content-type' => 'application/json' })
  end

  it 'lists the flights near a point, also south of the equator, as a table' do
    request = serve(feed, 'bounds' => '-33.72,-34.08,150.983,151.417', 'airline' => 'QFA')

    expect(run('near', '-33.9', '151.2', '--radius', '20', '--airline', 'QFA')).to eq(0)

    expect(request).to have_been_requested
    expect(out.string).to eq(<<~TABLE)
      CALLSIGN  FLIGHT  REG     TYPE  ROUTE    ALTITUDE  SPEED   HDG   DISTANCE
      QFA401    QF401   VH-VZA  B738  SYD-MEL  FL370     453 kt  101°  0 km
      -         -       -       -     -        900 ft    60 kt   5°    11 km
    TABLE
  end

  it 'leaves out what is on the ground when asked' do
    serve(feed.merge('c' => ['A', -33.9, 151.2, 0, 0, 0, '', '', 'GRND', '', 1, '', '', '', 1, 0, 'FIRE1']))

    run('near', '-33.9', '151.2', '--airborne', '--json')

    expect(JSON.parse(out.string).map { |flight| flight['id'] }).to eq(%w[a b])
  end

  it 'lists the flights of a zone as JSON or GeoJSON' do
    stub_request(:get, FlightRadar::Core::ZONES_DATA_URL).to_return(
      body: JSON.generate(europe: { tl_y: 72.57, tl_x: -16.96, br_y: 33.57, br_x: 53.05 }),
      headers: { 'content-type' => 'application/json' }
    )
    serve(feed, 'bounds' => '72.57,33.57,-16.96,53.05', 'limit' => '2')

    expect(run('flights', '--zone', 'europe', '--limit', '2', '--json')).to eq(0)
    expect(JSON.parse(out.string).map { |flight| flight['registration'] }).to eq(['VH-VZA', nil])

    out.truncate(out.rewind)
    run('flights', '--zone', 'europe', '--limit', '2', '--geojson')
    expect(JSON.parse(out.string)).to include('type' => 'FeatureCollection')
  end

  it 'searches' do
    stub_request(:get, FlightRadar::Core::SEARCH_DATA_URL).with(query: hash_including('query' => 'LOT')).to_return(
      body: JSON.generate(results: [{ id: 'LOT', label: 'LOT (LOT / LO)', type: 'operator' }]),
      headers: { 'content-type' => 'application/json' }
    )

    expect(run('search', 'LOT')).to eq(0)
    expect(out.string).to eq("operator  LOT         LOT (LOT / LO)\n")
  end

  it 'explains itself when the command is wrong' do
    expect([run('fly'), run('near', '52.2'), run('near', 'here', 'there'), run('flights', '--radius', 'far'), run])
      .to eq([2, 2, 2, 2, 2])
    expect(err.string).to include('unknown command: fly', 'Usage: flight_radar COMMAND')
    expect(out.string).to be_empty
  end

  it 'reports a failure of the service without a backtrace' do
    stub_request(:get, FlightRadar::Core::FLIGHT_DATA_URL).with(query: { flight: 'x' }).to_return(status: 403)

    expect(run('details', 'x')).to eq(1)
    expect(err.string).to match(/\AFlightradar24 answered 403 .*\n\z/)
  end
end
