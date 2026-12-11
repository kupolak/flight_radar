<img src="https://www.flightradar24.com/blog/wp-content/uploads/2020/04/Hi_Res_Transparent-2.jpg" width="200"/>


**Fetch aircraft data from Flightradar24.**

# Table of Contents
- [Installation](#installation)
- [Command Line](#command-line)
- [Usage](#usage)
    - [Airlines](#airlines)
    - [Airport](#airport)
    - [Airports](#airports)
    - [Zones](#zones)
    - [Flights](#flights)
    - [Flight Details](#flight-details)
    - [Flights by Airline](#flights-by-airline)
    - [Flights by Bounds](#flights-by-bounds)
    - [Flights by Zone](#flights-by-zone)
    - [Flights near a Point](#flights-near-a-point)
    - [Trail](#trail)
    - [Tracking a Flight](#tracking-a-flight)
    - [GeoJSON](#geojson)
    - [Search](#search)
    - [Most Tracked Flights](#most-tracked-flights)
    - [Airline Logo](#airline-logo)
    - [Country Flag](#country-flag)
    - [Errors](#errors)
- [Documentation](#documentation)
- [Development](#development)
- [Contributing](#contributing)
- [License](#license)
- [Code of Conduct](#code-of-conduct)


## Installation

Add this line to your application's Gemfile:

```ruby
gem 'flight_radar'
```

And then execute:

    $ bundle install

Or install it yourself as:

    $ gem install flight_radar

## Command line

The gem installs a `flight_radar` command:

    $ flight_radar near 52.23 21.01 --radius 80
    CALLSIGN  FLIGHT  REG     TYPE  ROUTE    ALTITUDE  SPEED   HDG   DISTANCE
    LOT3KM    LO335   SP-LIN  E175  WAW-FRA  3200 ft   190 kt  293°  7 km
    RYR8CD    FR1902  9H-QAA  B738  KRK-GDN  FL370     453 kt  352°  41 km

    $ flight_radar near 52.23 21.01 --airborne
    $ flight_radar flights --zone poland --airline LOT
    $ flight_radar flights --zone europe --geojson > flights.geojson
    $ flight_radar search LOT
    $ flight_radar details 42ecfade

`--json` prints the flights as JSON and `--geojson` as a GeoJSON FeatureCollection; `flight_radar --help` lists every option.

## Usage

### Airlines

```ruby
FlightRadar.airlines
```

**Sample response:**

```ruby
[
  {"Name"=>"21 Air", "Code"=>"2I", "ICAO"=>"CSB"},
  {"Name"=>"25Only Aviation", "Code"=>"", "ICAO"=>"ONY"},
  {"Name"=>"40-Mile Air", "Code"=>"Q5", "ICAO"=>"MLA"},
# ...
]
```

### Airport

Get traffic statistics for a specific airport.

```ruby
FlightRadar.airport("LAX")
```

**Sample response:**

```ruby
{
  "details" => {
    "name" => "Los Angeles International Airport",
    "code" => {
      "iata" => "LAX",
      "icao" => "KLAX"
    },
    "position" => {
      "latitude" => 33.942536,
      "longitude" => -118.408075,
      "altitude" => 125,
      "country" => {
        "name" => "United States",
        "code" => "USA"
      },
      "region" => {
        "city" => "Los Angeles"
      }
    },
    # ...
  }
}
```

### Airports

The world's open airports that have an IATA code (about 9,000).

```ruby
FlightRadar.airports
```

**Sample response:**

```ruby
[
  {"name" => "Warsaw Chopin Airport", "iata" => "WAW", "icao" => "EPWA", "lat" => 52.165699, "lon" => 20.9671,
   "alt" => 362, "country" => "PL", "city" => "Warsaw"},
  # ...
]
```

Flightradar24 no longer publishes a list of airports, so this one comes from
[OurAirports](https://ourairports.com/data/) (public domain). It is about 12 MB, downloaded on the first
call and remembered for an hour, like `airlines` and `zones`.

### Zones

```ruby
FlightRadar.zones
```

**Sample response:**
```ruby
{
  "europe" => {
    "tl_y" => 72.57,
    "tl_x" => -16.96,
    "br_y" => 33.57,
    "br_x" => 53.05,
    "subzones" => {
      "poland" => {
        "tl_y" => 56.86,
        "tl_x" => 11.06,
        "br_y" => 48.22,
        "br_x" => 28.26
      },
      "germany" => {
        "tl_y" => 57.92,
        "tl_x" => 1.81,
        "br_y" => 45.81,
        "br_x" => 16.83
      },
      # ...
    }
  }
}
```

### Flights

```ruby
flights = FlightRadar.flights
```

Returns `FlightRadar::Flight` objects. Their values are numbers, and `nil` where Flightradar24 does not know:

```ruby
flight = flights.first
flight.id             # => "42ecfade"
flight.registration   # => "9H-QAA"
flight.aircraft_code  # => "B738"
flight.number         # => "FR1234"
flight.callsign       # => "RYR1234"
flight.latitude       # => 35.7
flight.longitude      # => 17.48
flight.altitude       # => 37000 (feet)
flight.flight_level   # => "FL370"
flight.ground_speed   # => 453 (knots)
flight.heading        # => 101 (degrees)
flight.vertical_speed # => -640 (feet per minute)
flight.on_ground?     # => false
flight.to_s           # => "<(B738) 9H-QAA - Altitude: 37000 - Ground Speed: 453 - Heading: 87>"

flights.reject(&:on_ground?).max_by(&:altitude)
```

Also: `icao_24bit`, `squawk`, `time` (Unix time), `origin_airport_iata`, `destination_airport_iata`,
`airline_iata`, `airline_icao`.

Every request sends the parameters in `FlightRadar.config`. Change one for a single call or for all:

```ruby
FlightRadar.flights(limit: "100")
FlightRadar.config[:gnd] = "0" # leave out aircraft on the ground
```

### Flight Details

Get detailed information about a specific flight.

```ruby
flight_id = FlightRadar.flights.sample.id
FlightRadar.flight_details(flight_id)
```

**Sample response:**

```ruby
{
  "identification" => {
    "id" => "2aaadc48",
    "row" => 5175915984,
    "number" => {
      "default" => "F980",
      "alternative" => nil
    },
    "callsign" => "FFT80"
  },
  "status" => {
    "live" => true,
    "text" => "Estimated- 14:01",
    "icon" => "green",
    "estimated" => nil,
    "ambiguous" => false,
    "generic" => {
      "status" => {
        "text" => "estimated",
        "color" => "green",
        "type" => "arrival"
      },
      "eventTime" => {
        "utc" => 1643652087,
        "local" => 1643637687
      }
    }
  },
  # ...
}
```

### Flights by airline

```ruby
airline = "LOT"
FlightRadar.flights(airline: airline)
```

**Sample response** (each flight printed with `to_s`):

```ruby
[
  "<(B789) SP-LSG - Altitude: 39992 - Ground Speed: 451 - Heading: 87>",
  "<(B788) SP-LRA - Altitude: 38975 - Ground Speed: 537 - Heading: 87>",
  "<(B788) SP-LRB - Altitude: 38000 - Ground Speed: 463 - Heading: 87>",
  "<(E195) SP-LNF - Altitude: 31675 - Ground Speed: 420 - Heading: 87>",
  "<(B38M) SP-LVF - Altitude: 38000 - Ground Speed: 460 - Heading: 87>",
  "<(E195) SP-LNB - Altitude: 22475 - Ground Speed: 366 - Heading: 87>",
  "<(B789) SP-LSF - Altitude: 36000 - Ground Speed: 440 - Heading: 87>",
# ...
]
```

### Flights by bounds

```ruby
zone = FlightRadar.zones["oceania"]
bounds = FlightRadar.bounds(zone)
FlightRadar.flights(bounds: bounds)
```

**Sample response** (each flight printed with `to_s`):

```ruby
[
  "<(B788) VT-ANP - Altitude: 41000 - Ground Speed: 494 - Heading: 87>",
  "<(B738) VT-AXZ - Altitude: 37000 - Ground Speed: 436 - Heading: 87>",
  "<(B772) PH-BQA - Altitude: 32000 - Ground Speed: 496 - Heading: 87>",
  "<(A388) 9V-SKS - Altitude: 33996 - Ground Speed: 498 - Heading: 87>",
  "<(B77L) A7-BFY - Altitude: 32000 - Ground Speed: 478 - Heading: 87>",
  "<(B78X) 9V-SCA - Altitude: 38996 - Ground Speed: 514 - Heading: 87>",
  "<(B77W) A6-ENU - Altitude: 34000 - Ground Speed: 504 - Heading: 87>",
  "<(A359) OH-LWF - Altitude: 40004 - Ground Speed: 476 - Heading: 87>",
# ...
]
```


### Flights by zone

Any zone or subzone of `FlightRadar.zones`, by name:

```ruby
FlightRadar.flights(zone: "poland")
FlightRadar.zone("poland") # => {"tl_y"=>56.86, "tl_x"=>11.06, "br_y"=>48.22, "br_x"=>28.26}
```

### Flights near a point

Flights within a radius (kilometres, 50 by default) of a point, nearest first:

```ruby
warsaw = [52.23, 21.01]
FlightRadar.flights_near(*warsaw, radius: 80).each do |flight|
  puts "#{flight.callsign}: #{flight.distance_to(*warsaw).round} km, #{flight.flight_level}"
end
```

### Trail

A flight reads its details and the positions recorded so far, oldest first, when asked:

```ruby
flight.details            # as FlightRadar.flight_details(flight.id); asked once
flight.trail.last
# => #<data FlightRadar::TrailPoint latitude=52.78, longitude=18.91, altitude=41000, ground_speed=456, heading=154, time=1796951232>
```

### Tracking a flight

Yields the details now and then every `every` seconds, until the flight is no longer live or the block answers `:stop`:

```ruby
FlightRadar.track(flight.id, every: 30) do |details|
  position = details["trail"].first
  puts "#{position["lat"]}, #{position["lng"]} at #{position["alt"]} ft"
end
```

### GeoJSON

```ruby
FlightRadar.geojson(FlightRadar.flights(zone: "poland")) # a FeatureCollection for Leaflet, Mapbox, ...
flight.to_geojson                                        # one Feature
flight.to_h                                              # every value by name
```

### Airline logo

```ruby
iata = "TK"
icao = "THY"
FlightRadar.airline_logo(iata, icao)
```

**Sample response:**

```ruby
%w[https://cdn.flightradar24.com/assets/airlines/logotypes/TK_THY.png https://www.flightradar24.com/static/images/data/operators/THY_logo0.png]
```


### Country flag

Get the URL of a country flag image.

```ruby
FlightRadar.country_flag("Poland")
```

**Sample response:**

```ruby
"https://www.flightradar24.com/static/images/data/flags-small/poland.gif"
```

### Search

Search for flights, airports, and airlines.

```ruby
FlightRadar.search("LOT", 10)
```

**Sample response:**

```ruby
{
  "results" => [
    {
      "id" => "LOT",
      "label" => "LOT (LOT / LO)",
      "detail" => {
        "operator_id" => 11,
        "iata" => "LO",
        "logo" => "https://cdn.flightradar24.com/assets/airlines/logotypes/11.png"
      },
      "type" => "operator",
      "match" => "icao",
      "name" => "LOT"
    },
    # ...
  ],
  "stats" => {
    "total" => {
      "all" => 42,
      "airport" => 12,
      "operator" => 15,
      "live" => 8
    }
  }
}
```

### Most Tracked Flights

Get the most tracked flights in real-time.

```ruby
FlightRadar.most_tracked
```

**Sample response:**

```ruby
{
  "data" => [
    {
      "flight_id" => "2abc1234",
      "flight" => "AA100",
      "callsign" => "AAL100",
      "squawk" => "1234",
      "clicks" => 5420,
      # ...
    },
    # ...
  ],
  "update_time" => 1700000000,
  "version" => 1
}
```

### Errors

A method that asks Flightradar24 raises `FlightRadar::Error` when the service cannot be reached,
refuses the request or does not answer with data. Requests time out after 15 seconds.

```ruby
begin
  FlightRadar.flights
rescue FlightRadar::Error => e
  warn e.message # => "Flightradar24 answered 403 (https://...)"
end
```

When Flightradar24 answers 429 (too many requests), the request is repeated up to twice, after the pause
the service asks for. `airlines` and `zones` are remembered for an hour; `FlightRadar.clear_cache` forgets them.

Flightradar24 changes its unofficial endpoints without notice; an endpoint that has gone answers with this error.

## Documentation

Live documentation of the gem is available [at this GitHub page](https://kupolak.github.io/flight_radar/).

## Development

`bundle exec rake` runs the specs and RuboCop. The specs answer for Flightradar24 themselves and need no
network; `LIVE=1 bundle exec rspec` also runs the ones that ask the real service.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and the created tag, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/kupolak/flight_radar. This project is intended to be a safe, welcoming space for collaboration, and contributors are expected to adhere to the [code of conduct](https://github.com/[USERNAME]/flight_radar/blob/master/CODE_OF_CONDUCT.md).

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).

## Code of Conduct

Everyone interacting in the FlightRadar project's codebases, issue trackers, chat rooms and mailing lists is expected to follow the [code of conduct](https://github.com/kupolak/flight_radar/blob/main/CODE_OF_CONDUCT.md).
