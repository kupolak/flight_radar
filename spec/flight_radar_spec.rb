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

  it 'lists airports' do
    answer(core::AIRPORTS_DATA_URL, { rows: [{ name: 'Warsaw Chopin', iata: 'WAW' }] })

    expect(FlightRadar.airports).to eq([{ 'name' => 'Warsaw Chopin', 'iata' => 'WAW' }])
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

    it 'finds the logo of an airline' do
      expect(FlightRadar.airline_logo('TK', 'THY').first).to match(%r{^https://})
    end
  end
end
