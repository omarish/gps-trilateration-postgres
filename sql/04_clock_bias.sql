-- Four-satellite fix that also recovers the receiver's clock bias, in ECEF.
--
-- Brute-force grid search over (altitude, clock_bias). The query is correct
-- but slow — ~1M candidate pairs — which is the whole point of the post:
-- this is the antithesis of how a relational database should be used.
--
-- Synthetic setup: receiver at (-78.503, 38.033, 500m) with a +500 ns clock
-- bias. The measured time_diffs encode (true_range/c + bias). The grid
-- search should recover altitude=500 m, bias=+500 ns.

WITH constants AS (SELECT 299792458.0 AS c),
l1_nav_messages AS (
  SELECT 0 AS id, 38.123 AS lat, -78.123 AS lng, 20200000 AS alt, 0.0673791959 AS time_diff UNION ALL
  SELECT 1 AS id, 39.456 AS lat, -77.456 AS lng, 20200000 AS alt, 0.0673902294 AS time_diff UNION ALL
  SELECT 2 AS id, 37.789 AS lat, -79.789 AS lng, 20200000 AS alt, 0.0673834284 AS time_diff UNION ALL
  SELECT 3 AS id, 36.123 AS lat, -80.123 AS lng, 20200000 AS alt, 0.0674014016 AS time_diff
),
target_sats AS (
  SELECT
    id,
    ST_Transform(ST_SetSRID(ST_MakePoint(lng, lat, alt), 4326), 4978) AS geom_ecef,
    time_diff
  FROM l1_nav_messages
),
altitude_guesses AS (
  SELECT
    h AS guess_alt,
    ST_Transform(ST_SetSRID(ST_MakePoint(-78.503, 38.033, h), 4326), 4978) AS geom_ecef
  FROM generate_series(-100, 10000, 10) AS h
),
clock_bias_guesses AS (
  SELECT generate_series(-5000, 5000, 10) AS t_bias_ns
)
SELECT
  ag.guess_alt AS calculated_altitude_meters,
  cbg.t_bias_ns AS calculated_clock_bias_ns,
  (
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_sats WHERE id=0)) - (constants.c * ((SELECT time_diff FROM target_sats WHERE id=0) - (cbg.t_bias_ns / 1e9)))) +
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_sats WHERE id=1)) - (constants.c * ((SELECT time_diff FROM target_sats WHERE id=1) - (cbg.t_bias_ns / 1e9)))) +
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_sats WHERE id=2)) - (constants.c * ((SELECT time_diff FROM target_sats WHERE id=2) - (cbg.t_bias_ns / 1e9)))) +
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_sats WHERE id=3)) - (constants.c * ((SELECT time_diff FROM target_sats WHERE id=3) - (cbg.t_bias_ns / 1e9))))
  ) AS total_error
FROM altitude_guesses ag
CROSS JOIN clock_bias_guesses cbg, constants
ORDER BY total_error ASC LIMIT 1;
