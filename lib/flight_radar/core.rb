# frozen_string_literal: true

module FlightRadar
  # The Flightradar24 addresses the gem reads.
  module Core
    CDN_FLIGHT_RADAR_BASE_URL = 'https://cdn.flightradar24.com'
    FLIGHT_RADAR_BASE_URL = 'https://www.flightradar24.com'
    DATA_LIVE_BASE_URL = 'https://data-live.flightradar24.com'
    DATA_CLOUD_BASE_URL = 'https://data-cloud.flightradar24.com'

    MOST_TRACKED_URL = "#{FLIGHT_RADAR_BASE_URL}/flights/most-tracked".freeze
    SEARCH_DATA_URL = "#{FLIGHT_RADAR_BASE_URL}/v1/search/web/find".freeze

    REAL_TIME_FLIGHT_TRACKER_DATA_URL = "#{DATA_CLOUD_BASE_URL}/zones/fcgi/feed.js".freeze
    FLIGHT_DATA_URL = "#{DATA_LIVE_BASE_URL}/clickhandler/".freeze

    AIRPORT_DATA_URL = "#{DATA_LIVE_BASE_URL}/airports/traffic-stats/".freeze
    AIRPORTS_DATA_URL = "#{FLIGHT_RADAR_BASE_URL}/_json/airports.php".freeze
    AIRLINES_DATA_URL = "#{FLIGHT_RADAR_BASE_URL}/_json/airlines.php".freeze
    ZONES_DATA_URL = "#{FLIGHT_RADAR_BASE_URL}/js/zones.js.php".freeze

    COUNTRY_FLAG_URL = "#{FLIGHT_RADAR_BASE_URL}/static/images/data/flags-small/".freeze
    AIRLINE_LOGO_URL = "#{CDN_FLIGHT_RADAR_BASE_URL}/assets/airlines/logotypes/".freeze
    ALTERNATIVE_AIRLINE_LOGO_URL = "#{FLIGHT_RADAR_BASE_URL}/static/images/data/operators/".freeze
  end
end
