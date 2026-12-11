# frozen_string_literal: true

require 'flight_radar'
require 'webmock/rspec'

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  config.before { FlightRadar.clear_cache }

  # The specs answer for Flightradar24 themselves. Those tagged :live ask the real service
  # and run only on request: LIVE=1 bundle exec rspec
  config.filter_run_excluding :live unless ENV['LIVE']
  config.around(:each, :live) do |example|
    WebMock.allow_net_connect!
    example.run
  ensure
    WebMock.disable_net_connect!
  end
end
