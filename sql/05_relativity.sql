-- Full pipeline: ephemeris -> satellite ECEF -> grid search over (altitude,
-- clock bias), now subtracting each satellite's broadcast relativistic
-- correction (t_relativity) from the measured travel time before computing
-- ranges. Requires st_gps_ephemeris_to_wgs84 from 00_ephemeris_function.sql.
--
-- Synthetic setup: receiver at (-78.503, 38.033, 500m), bias=+500 ns. The
-- time_diff values are precomputed from the ephemeris-derived satellite
-- positions so the math closes and the grid search recovers altitude and
-- bias correctly. The four "satellites" here happen to land over the
-- Pacific — not realistic geometry, but enough to exercise the algorithm.

WITH constants AS (SELECT 299792458.0 AS c),
l1_nav_messages AS (
  SELECT
    0 AS id, 0.0913096706 AS time_diff, 0.000000012 AS t_relativity,
    5153.654 AS sqrt_a, 0.005 AS e, 1.543 AS m_0, 1.012 AS omega,
    0.958 AS i_0, 0.512 AS omega_0, 1.12e-9 AS delta_n, -1.23e-8 AS omega_dot,
    1.12e-10 AS i_dot, 1.2e-6 AS cuc, 1.3e-6 AS cus, 1.4e-6 AS crc, 1.5e-6 AS crs,
    1.6e-6 AS cic, 1.7e-6 AS cis, 259200.0 AS toe, 262800.0 AS current_t
  UNION ALL
  SELECT 1, 0.0914042868, 0.000000015, 5153.111, 0.004, 1.1, 1.2, 0.9, 0.5, 1e-9, -1e-8, 1e-10, 1e-6, 1e-6, 1e-6, 1e-6, 1e-6, 1e-6, 259200.0, 262800.0
  UNION ALL
  SELECT 2, 0.0899936150, 0.000000009, 5153.222, 0.003, 1.2, 1.3, 0.8, 0.6, 1e-9, -1e-8, 1e-10, 1e-6, 1e-6, 1e-6, 1e-6, 1e-6, 1e-6, 259200.0, 262800.0
  UNION ALL
  SELECT 3, 0.0877263322, 0.000000011, 5153.333, 0.002, 1.3, 1.4, 0.7, 0.7, 1e-9, -1e-8, 1e-10, 1e-6, 1e-6, 1e-6, 1e-6, 1e-6, 1e-6, 259200.0, 262800.0
),
target_sats AS (
  SELECT
    id, time_diff, t_relativity,
    ST_Transform(
      st_gps_ephemeris_to_wgs84(
        sqrt_a, e, m_0, omega, i_0, omega_0, delta_n, omega_dot, i_dot,
        cuc, cus, crc, crs, cic, cis, toe, current_t
      ),
      4978
    ) AS geom_ecef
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
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_sats WHERE id=0)) - (constants.c * (((SELECT time_diff FROM target_sats WHERE id=0) - (SELECT t_relativity FROM target_sats WHERE id=0)) - (cbg.t_bias_ns / 1e9)))) +
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_sats WHERE id=1)) - (constants.c * (((SELECT time_diff FROM target_sats WHERE id=1) - (SELECT t_relativity FROM target_sats WHERE id=1)) - (cbg.t_bias_ns / 1e9)))) +
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_sats WHERE id=2)) - (constants.c * (((SELECT time_diff FROM target_sats WHERE id=2) - (SELECT t_relativity FROM target_sats WHERE id=2)) - (cbg.t_bias_ns / 1e9)))) +
    ABS(ST_3DDistance(ag.geom_ecef, (SELECT geom_ecef FROM target_sats WHERE id=3)) - (constants.c * (((SELECT time_diff FROM target_sats WHERE id=3) - (SELECT t_relativity FROM target_sats WHERE id=3)) - (cbg.t_bias_ns / 1e9))))
  ) AS total_error
FROM altitude_guesses ag
CROSS JOIN clock_bias_guesses cbg, constants
ORDER BY total_error ASC LIMIT 1;
