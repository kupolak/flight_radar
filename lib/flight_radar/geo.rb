# frozen_string_literal: true

module FlightRadar
  # Distances on the globe.
  module Geo
    # Kilometres in one degree of latitude.
    KM_PER_DEGREE = 111.195

    module_function

    # The distance between two points along the ground (great circle), in kilometres.
    #
    # @return [Float]
    def distance(latitude, longitude, other_latitude, other_longitude) # rubocop:disable Metrics/AbcSize -- haversine
      from = radians(latitude)
      to = radians(other_latitude)
      across = radians(other_longitude - longitude)
      half = (Math.sin((to - from) / 2)**2) + (Math.cos(from) * Math.cos(to) * (Math.sin(across / 2)**2))
      2 * Math.asin(Math.sqrt(half)) / radians(1) * KM_PER_DEGREE
    end

    # The box around a circle, as Flightradar24 takes bounds: "north,south,west,east".
    # ponytail: a box in degrees, so not for circles that reach a pole or cross the 180th meridian.
    #
    # @return [String]
    def box(latitude, longitude, radius)
      north_south = radius / KM_PER_DEGREE
      east_west = north_south / Math.cos(radians(latitude))
      [latitude + north_south, latitude - north_south, longitude - east_west, longitude + east_west]
        .map { |degrees| degrees.round(3) }.join(',')
    end

    def radians(degrees)
      degrees * Math::PI / 180
    end
  end
end
