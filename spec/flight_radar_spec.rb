# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FlightRadar do
  core = FlightRadar::Core

  def answer(url, body, query: nil, status: 200)
    stub = stub_request(:get, url)
    stub = stub.with(query:) if query
    stub.to_return(status:, body: body.is_a?(String) ? body : JSON.generate(body),
                   headers: { 'content-type' => 'application/json' })
  end

  it 'lists airlines' do
    answer(core::AIRLINES_DATA_URL, { version: 1, rows: [{ Name: 'LOT', Code: 'LO', ICAO: 'LOT' }] })

    expect(FlightRadar.airlines).to eq([{ 'Name' => 'LOT', 'Code' => 'LO', 'ICAO' => 'LOT' }])
  end

  describe '.airports' do
    let(:csv) do
      <<~CSV
        "type","name","latitude_deg","longitude_deg","elevation_ft","iso_country","municipality","icao_code","iata_code"
        "large_airport","Warsaw Chopin Airport",52.165699,20.9671,362,"PL","Warsaw","EPWA","WAW"
        "heliport","Total RF Heliport",40.07,-74.93,11,"US","Bensalem",,
        "closed","Berlin Tegel",52.56,13.29,122,"DE","Berlin","EDDT","TXL"
        "small_airport","Łąka, ""Airstrip""",1.5,-2.5,,"PL",,,"XXA"
      CSV
    end

    def serve(body)
      stub_request(:get, FlightRadar::Airports::URL).to_return(body:, headers: { 'content-type' => 'text/csv' })
    end

    it 'lists the open airports that have an IATA code, once' do
      request = serve(csv)

      airports = 2.times.map { FlightRadar.airports }.last

      expect(airports).to eq(
        [{ 'name' => 'Warsaw Chopin Airport', 'iata' => 'WAW', 'icao' => 'EPWA', 'lat' => 52.165699,
           'lon' => 20.9671, 'alt' => 362, 'country' => 'PL', 'city' => 'Warsaw' },
         { 'name' => 'Łąka, "Airstrip"', 'iata' => 'XXA', 'icao' => nil, 'lat' => 1.5,
           'lon' => -2.5, 'alt' => nil, 'country' => 'PL', 'city' => nil }]
      )
      expect(request).to have_been_requested.once
    end

    it 'says so when the list is something else' do
      serve('<html>Not found</html>')

      expect { FlightRadar.airports }.to raise_error(FlightRadar::Error, /OurAirports/)
    end

    it 'says so when the list cannot be had' do
      stub_request(:get, FlightRadar::Airports::URL).to_return(status: 404)

      expect { FlightRadar.airports }.to raise_error(FlightRadar::Error, /answered 404/)
    end
  end

  it 'reads the traffic statistics of an airport' do
    answer(core::AIRPORT_DATA_URL, { details: { name: 'Warsaw Chopin' } }, query: { airport: 'WAW' })

    expect(FlightRadar.airport('WAW')).to eq('details' => { 'name' => 'Warsaw Chopin' })
  end

  it 'reads the zones and turns one into bounds' do
    europe = { 'tl_y' => 72.57, 'tl_x' => -16.96, 'br_y' => 33.57, 'br_x' => 53.05 }
    answer(core::ZONES_DATA_URL, { version: 4, europe: })

    expect(FlightRadar.zones).to eq('europe' => europe)
    expect(FlightRadar.bounds(europe)).to eq('72.57,33.57,-16.96,53.05')
  end

  describe '.flights' do
    let(:feed) do
      { full_count: 17_056, version: 4, stats: {},
        '42ecfade' => ['4D235C', 35.70, 17.48, 101, 37_000, 453, '2041', 'F-LMML1', 'B738', '9H-QAA',
                       1_796_950_857, 'MLA', 'WAW', 'FR1234', 0, -640, 'RYR1234', 0, 'RYR'] }
    end

    it 'turns the feed into flights, without the feed\'s own counters' do
      answer(core::REAL_TIME_FLIGHT_TRACKER_DATA_URL, feed, query: hash_including({}))

      flights = FlightRadar.flights

      expect(flights.map(&:id)).to eq(['42ecfade'])
      expect(flights.first).to have_attributes(registration: '9H-QAA', altitude: 37_000)
    end

    it 'sends the defaults, the filters and the bounds encoded once' do
      request = answer(core::REAL_TIME_FLIGHT_TRACKER_DATA_URL, feed,
                       query: hash_including('airline' => 'RYR', 'bounds' => '72.57,33.57,-16.96,53.05',
                                             'limit' => '10', 'adsb' => '1'))

      FlightRadar.flights(airline: 'RYR', bounds: '72.57,33.57,-16.96,53.05', limit: '10')

      expect(request).to have_been_requested
      expect(FlightRadar.config[:limit]).to eq('5000')
    end
  end

  describe 'zones by name' do
    let(:poland) { { 'tl_y' => 56.86, 'tl_x' => 11.06, 'br_y' => 48.22, 'br_x' => 28.26 } }

    before do
      answer(core::ZONES_DATA_URL, { version: 4, europe: { tl_y: 72.57, tl_x: -16.96, br_y: 33.57, br_x: 53.05,
                                                           subzones: { poland: } } })
    end

    it 'finds a zone and a subzone' do
      expect(FlightRadar.zone('europe')).to include('tl_y' => 72.57)
      expect(FlightRadar.zone(:poland)).to eq(poland)
    end

    it 'refuses a name Flightradar24 does not have' do
      expect { FlightRadar.zone('atlantis') }.to raise_error(ArgumentError, /atlantis/)
    end

    it 'lists the flights of a zone' do
      request = answer(core::REAL_TIME_FLIGHT_TRACKER_DATA_URL, {},
                       query: hash_including('bounds' => '56.86,48.22,11.06,28.26'))

      FlightRadar.flights(zone: 'poland')

      expect(request).to have_been_requested
      expect(a_request(:get, core::REAL_TIME_FLIGHT_TRACKER_DATA_URL).with(query: hash_including('zone')))
        .not_to have_been_made
    end
  end

  describe '.flights_near' do
    # Warsaw; one aircraft 8 km away, one 30 km away, one in the corner of the box and one without a position.
    let(:feed) do
      { 'near' => ['A', 52.30, 21.00], 'far' => ['B', 52.50, 21.00], 'corner' => ['C', 52.67, 21.72],
        'unknown' => ['D', nil, nil] }
    end

    it 'asks for the box around the point and answers what is within the radius, nearest first' do
      request = answer(core::REAL_TIME_FLIGHT_TRACKER_DATA_URL, feed,
                       query: hash_including('bounds' => '52.68,51.78,20.266,21.734', 'airline' => 'LOT'))

      flights = FlightRadar.flights_near(52.23, 21.00, radius: 50, airline: 'LOT')

      expect(request).to have_been_requested
      expect(flights.map(&:id)).to eq(%w[near far])
      expect(flights.first.distance_to(52.23, 21.00)).to be_within(0.1).of(7.8)
    end
  end

  it 'measures the distance along the ground' do
    expect(FlightRadar::Geo.distance(52.1657, 20.9671, 50.0777, 19.7848)).to be_within(1).of(246) # Warsaw - Krakow
  end

  it 'turns flights into GeoJSON, leaving out those without a position' do
    flights = [FlightRadar::Flight.new('a', ['A', 52.3, 21.0, 90, 1000]), FlightRadar::Flight.new('b', ['B'])]

    collection = FlightRadar.geojson(flights)

    expect(collection[:type]).to eq('FeatureCollection')
    expect(collection[:features].map do |feature|
      feature[:geometry]
    end).to eq([{ type: 'Point', coordinates: [21.0, 52.3] }])
    expect(JSON.parse(JSON.generate(collection)).dig('features', 0, 'properties', 'altitude')).to eq(1000)
  end

  describe '.track' do
    def details(live)
      { status: { live: } }
    end

    before { allow(FlightRadar).to receive(:sleep) }

    it 'yields the details until the flight is no longer live' do
      answers = [true, true, false].map do |live|
        { body: JSON.generate(details(live)), headers: { 'content-type' => 'application/json' } }
      end
      stub_request(:get, core::FLIGHT_DATA_URL).with(query: { flight: 'x' }).to_return(*answers)
      seen = []

      last = FlightRadar.track('x', every: 30) { |read| seen << read.dig('status', 'live') }

      expect(seen).to eq([true, true, false])
      expect(last).to eq('status' => { 'live' => false })
      expect(FlightRadar).to have_received(:sleep).with(30).twice
    end

    it 'stops when the block says so' do
      answer(core::FLIGHT_DATA_URL, details(true), query: { flight: 'x' })

      FlightRadar.track('x') { :stop }

      expect(FlightRadar).not_to have_received(:sleep)
    end
  end

  describe 'remembering what seldom changes' do
    it 'asks for the airlines and the zones once' do
      airlines = answer(core::AIRLINES_DATA_URL, { rows: [] })
      zones = answer(core::ZONES_DATA_URL, { version: 4 })

      2.times { [FlightRadar.airlines, FlightRadar.zones] }

      expect(airlines).to have_been_requested.once
      expect(zones).to have_been_requested.once
    end

    it 'asks again after an hour or when told to forget' do
      airlines = answer(core::AIRLINES_DATA_URL, { rows: [] })
      FlightRadar.airlines
      allow(Time).to receive(:now).and_return(Time.now + FlightRadar::CACHE_TTL + 1)
      FlightRadar.airlines
      FlightRadar.clear_cache
      FlightRadar.airlines

      expect(airlines).to have_been_requested.times(3)
    end
  end

  describe 'when Flightradar24 says it is asked too often' do
    let(:busy) { { status: 429, headers: { 'retry-after' => '7' } } }
    let(:waits) { [] }

    before { allow_any_instance_of(FlightRadar::Request).to receive(:sleep) { |_, seconds| waits << seconds } }

    it 'waits as long as asked and tries again' do
      stub_request(:get, core::MOST_TRACKED_URL).to_return(
        busy, { status: 429 }, { body: '{"data":[]}', headers: { 'content-type' => 'application/json' } }
      )

      expect(FlightRadar.most_tracked).to eq('data' => [])
      expect(waits).to eq([7, 2])
    end

    it 'gives up after two more tries' do
      request = stub_request(:get, core::MOST_TRACKED_URL).to_return(busy)

      expect { FlightRadar.most_tracked }.to raise_error(FlightRadar::Error, /answered 429/)
      expect(request).to have_been_requested.times(3)
    end
  end

  it 'reads the details of a flight' do
    answer(core::FLIGHT_DATA_URL, { identification: { id: '42ecfade' } }, query: { flight: '42ecfade' })

    expect(FlightRadar.flight_details('42ecfade')).to eq('identification' => { 'id' => '42ecfade' })
  end

  it 'searches, encoding the query' do
    request = answer(core::SEARCH_DATA_URL, { results: [] }, query: { query: 'LOT & co', limit: '10' })

    expect(FlightRadar.search('LOT & co', 10)).to eq('results' => [])
    expect(request).to have_been_requested
  end

  it 'reads the most tracked flights' do
    answer(core::MOST_TRACKED_URL, { data: [{ flight_id: '42ecfade' }] })

    expect(FlightRadar.most_tracked).to eq('data' => [{ 'flight_id' => '42ecfade' }])
  end

  it 'answers the logos that exist' do
    first = "#{core::AIRLINE_LOGO_URL}LO_LOT.png"
    answer(first, '')
    answer("#{core::ALTERNATIVE_AIRLINE_LOGO_URL}LOT_logo0.png", '', status: 404)

    expect(FlightRadar.airline_logo('LO', 'LOT')).to eq([first])
  end

  it 'builds the address of a country flag' do
    expect(FlightRadar.country_flag('United States'))
      .to eq('https://www.flightradar24.com/static/images/data/flags-small/united-states.gif')
  end

  describe 'when Flightradar24 does not answer with data' do
    it 'names the status of a refusal' do
      answer(core::AIRLINES_DATA_URL, '<html>Just a moment...</html>', status: 403)

      expect { FlightRadar.airlines }.to raise_error(FlightRadar::Error, /answered 403/)
    end

    it 'says so when the answer is not JSON' do
      stub_request(:get, core::AIRLINES_DATA_URL).to_return(body: '<html></html>',
                                                            headers: { 'content-type' => 'text/html' })

      expect { FlightRadar.airlines }.to raise_error(FlightRadar::Error, /JSON/)
    end

    it 'says so when the service cannot be reached' do
      stub_request(:get, core::AIRLINES_DATA_URL).to_timeout

      expect { FlightRadar.airlines }.to raise_error(FlightRadar::Error, /could not be reached/)
    end
  end

  # LIVE=1 bundle exec rspec: asks the real service, so it fails when Flightradar24 changes or is away.
  describe 'against Flightradar24', :live do
    it 'lists airlines' do
      expect(FlightRadar.airlines.count).to be >= 100
    end

    it 'reads the zones' do
      expect(FlightRadar.zones).to include('europe', 'northamerica', 'asia', 'africa')
    end

    it 'lists flights within bounds and reads the details of one' do
      flights = FlightRadar.flights(bounds: FlightRadar.bounds(FlightRadar.zones['europe']))

      expect(flights.count).to be >= 30
      expect(FlightRadar.flight_details(flights.first.id).dig('identification', 'id')).to eq(flights.first.id)
    end

    it 'reads the traffic statistics of an airport' do
      expect(FlightRadar.airport('LAX')).not_to be_empty
    end

    it 'reads the most tracked flights' do
      expect(FlightRadar.most_tracked['data']).not_to be_empty
    end

    it 'lists airports' do
      airports = FlightRadar.airports

      expect(airports.count).to be > 4000
      expect(airports.find { |airport| airport['iata'] == 'WAW' }).to include('icao' => 'EPWA', 'country' => 'PL')
    end

    it 'searches' do
      expect(FlightRadar.search('LOT', 5)['results']).not_to be_empty
    end

    it 'finds the logo of an airline' do
      expect(FlightRadar.airline_logo('TK', 'THY').first).to match(%r{^https://})
    end
  end
end
