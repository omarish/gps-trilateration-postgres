-- 3D trilateration via altitude grid search, in ECEF (EPSG:4978).
--
-- ECEF puts X/Y/Z in meters, so ST_3DDistance is dimensionally correct.
-- We project each satellite's WGS84 (lng, lat, alt) into ECEF, project each
-- candidate receiver (lng, lat, h_guess) into ECEF, then minimize the sum
-- of |measured_range - geometric_range| across the satellites.
--
-- Synthetic setup: receiver at (-78.503, 38.033, 500m), three "satellites"
-- ~20,200 km up; emission_time values are computed to be consistent with
-- the true geometry, so the grid search recovers altitude ~500 m.

WITH constants AS (
  SELECT 299792458.0 AS c, 1715284872.000000000 AS clock_time
),
l1_nav_messages AS (
  SELECT 0 AS id, 38.123 AS lat, -78.123 AS lng, 20200000 AS alt, 1715284871.9326212 AS emission_time UNION ALL
  SELECT 1 AS id, 39.456 AS lat, -77.456 AS lng, 20200000 AS alt, 1715284871.9326103 AS emission_time UNION ALL
  SELECT 2 AS id, 37.789 AS lat, -79.789 AS lng, 20200000 AS alt, 1715284871.9326172 AS emission_time
),
target_distances AS (
  SELECT
    id,
    ST_Transform(ST_SetSRID(ST_MakePoint(lng, lat, alt), 4326), 4978) AS geom_ecef,
    ((constants.clock_time - emission_time) * constants.c) AS true_distance
  FROM l1_nav_messages, constants
),
rough_2d_fix AS (
  SELECT -78.503 AS lng, 38.033 AS lat
),
altitude_guesses AS (
  SELECT
    h AS guess_alt,
    ST_Transform(
      ST_SetSRID(ST_MakePoint((SELECT lng FROM rough_2d_fix), (SELECT lat FROM rough_2d_fix), h), 4326),
      4978
    ) AS geom_ecef
  FROM generate_series(-100, 10000, 1) AS h
)
SELECT
  ag.guess_alt AS calculated_altitude_meters,
  (
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_distances WHERE id = 0)) - (SELECT true_distance FROM target_distances WHERE id = 0)) +
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_distances WHERE id = 1)) - (SELECT true_distance FROM target_distances WHERE id = 1)) +
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_distances WHERE id = 2)) - (SELECT true_distance FROM target_distances WHERE id = 2))
  ) AS total_error
FROM altitude_guesses ag
ORDER BY total_error ASC LIMIT 1;
