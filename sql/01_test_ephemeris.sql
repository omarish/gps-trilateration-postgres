-- Sanity-check the ephemeris function with synthetic orbital parameters.
-- Should print a WGS84 point (lon lat alt) somewhere in MEO range (~20,200 km up).

SELECT ST_AsText(
  st_gps_ephemeris_to_wgs84(
    5153.654321, 0.0054321, 1.54321, 1.01234, 0.95876, 0.51234, 1.123e-9, -1.234e-8, 1.123e-10,
    1.2e-6, 1.3e-6, 1.4e-6, 1.5e-6, 1.6e-6, 1.7e-6, 259200.0, 262800.0
  )
) AS satellite_wgs84;
