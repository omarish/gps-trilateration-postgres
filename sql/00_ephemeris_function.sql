-- Convert GPS ephemeris (Keplerian orbital parameters from L1 nav messages)
-- into a satellite position on the WGS84 ellipsoid, following IS-GPS-200.
--
-- Implements Kepler's equation (M = E - e*sin(E)) using a recursive CTE for
-- fixed-point iteration, then rotates the orbital-plane position into ECEF
-- and reprojects from EPSG:4978 (ECEF) to EPSG:4326 (WGS84 lon/lat/h).

CREATE EXTENSION IF NOT EXISTS postgis;

CREATE OR REPLACE FUNCTION st_gps_ephemeris_to_wgs84(
    sqrt_a float8, e float8, m_0 float8, omega float8,
    i_0 float8, omega_0 float8, delta_n float8,
    omega_dot float8, i_dot float8,
    cuc float8, cus float8, crc float8, crs float8, cic float8, cis float8,
    toe float8, current_t float8
)
RETURNS geometry AS $$
  WITH RECURSIVE constants AS (
    SELECT
      3.986005e14 AS mu,
      7.2921151467e-5 AS omega_e
  ),
  step1_prelim AS (
    SELECT
      (sqrt_a * sqrt_a) AS a,
      (current_t - toe) AS tk,
      SQRT(c.mu / POWER(sqrt_a * sqrt_a, 3)) AS n_0,
      c.omega_e
    FROM constants c
  ),
  step2_mean_anomaly AS (
    SELECT *, (m_0 + (n_0 + delta_n) * tk) AS mk
    FROM step1_prelim
  ),
  kepler_iter(iteration, ek, mk, e_val) AS (
    SELECT 0, mk, mk, e FROM step2_mean_anomaly
    UNION ALL
    SELECT iteration + 1, mk + e_val * SIN(ek), mk, e_val
    FROM kepler_iter
    WHERE iteration < 7
  ),
  kepler_solved AS (
    SELECT ek FROM kepler_iter ORDER BY iteration DESC LIMIT 1
  ),
  step3_true_anomaly AS (
    SELECT
      s2.*, ks.ek,
      ATAN2(SQRT(1 - e * e) * SIN(ks.ek), COS(ks.ek) - e) AS nu_k
    FROM step2_mean_anomaly s2 CROSS JOIN kepler_solved ks
  ),
  step4_perturbations AS (
    SELECT *,
      (nu_k + omega) AS phi_k,
      (cus * SIN(2 * (nu_k + omega)) + cuc * COS(2 * (nu_k + omega))) AS delta_uk,
      (crs * SIN(2 * (nu_k + omega)) + crc * COS(2 * (nu_k + omega))) AS delta_rk,
      (cis * SIN(2 * (nu_k + omega)) + cic * COS(2 * (nu_k + omega))) AS delta_ik
    FROM step3_true_anomaly
  ),
  step5_corrected AS (
    SELECT *,
      (phi_k + delta_uk) AS uk,
      (a * (1 - e * COS(ek)) + delta_rk) AS rk,
      (i_0 + delta_ik + i_dot * tk) AS ik,
      (omega_0 + (omega_dot - omega_e) * tk - omega_e * toe) AS omega_k
    FROM step4_perturbations
  ),
  step6_ecef AS (
    SELECT
      ((rk * COS(uk)) * COS(omega_k) - (rk * SIN(uk)) * COS(ik) * SIN(omega_k)) AS x_ecef,
      ((rk * COS(uk)) * SIN(omega_k) + (rk * SIN(uk)) * COS(ik) * COS(omega_k)) AS y_ecef,
      ((rk * SIN(uk)) * SIN(ik)) AS z_ecef
    FROM step5_corrected
  )
  SELECT
    ST_Transform(ST_SetSRID(ST_MakePoint(x_ecef, y_ecef, z_ecef), 4978), 4326)
  FROM step6_ecef
$$ LANGUAGE sql IMMUTABLE;
