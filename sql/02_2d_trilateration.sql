-- 2D trilateration: assume the receiver is at sea level, draw a circle of
-- radius (c * travel_time) around each satellite's sub-point, and intersect
-- them. The centroid of the intersection is the position estimate.
--
-- Note: emission_time values here imply ground-beacon-scale distances
-- (~30-200 km). Real GPS slant ranges (~20,000 km) exceed PostGIS's
-- geographic ST_Buffer projection domain, which is why the post argues
-- the 2D approach is only useful when treating emitters as near-ground.

WITH constants AS (
  SELECT
    299792458.0 AS c,
    1715284872.000000000 AS clock_time
),
l1_nav_messages AS (
  SELECT 0 AS id, 38.123 AS lat, -78.123 AS lng, 1715284871.999840000 AS emission_time, 500.0 AS error_margin UNION ALL
  SELECT 1 AS id, 39.456 AS lat, -77.456 AS lng, 1715284871.999530000 AS emission_time, 500.0 AS error_margin UNION ALL
  SELECT 2 AS id, 37.789 AS lat, -79.789 AS lng, 1715284871.999540000 AS emission_time, 500.0 AS error_margin
)
SELECT
  ST_AsText(
    ST_Centroid(
      ST_Intersection(
        ST_Intersection(
          ST_Buffer(
            ST_MakePoint((SELECT lng FROM l1_nav_messages WHERE id = 0), (SELECT lat FROM l1_nav_messages WHERE id = 0))::geography,
            ((clock_time - (SELECT emission_time FROM l1_nav_messages WHERE id = 0)) * c) + (SELECT error_margin FROM l1_nav_messages WHERE id = 0)
           )::geometry,
          ST_Buffer(
            ST_MakePoint((SELECT lng FROM l1_nav_messages WHERE id = 1), (SELECT lat FROM l1_nav_messages WHERE id = 1))::geography,
            ((clock_time - (SELECT emission_time FROM l1_nav_messages WHERE id = 1)) * c) + (SELECT error_margin FROM l1_nav_messages WHERE id = 1)
           )::geometry
        ),
        ST_Buffer(
          ST_MakePoint((SELECT lng FROM l1_nav_messages WHERE id = 2), (SELECT lat FROM l1_nav_messages WHERE id = 2))::geography,
          ((clock_time - (SELECT emission_time FROM l1_nav_messages WHERE id = 2)) * c) + (SELECT error_margin FROM l1_nav_messages WHERE id = 2)
         )::geometry
      )
    )
  ) AS estimated_position
FROM constants;
