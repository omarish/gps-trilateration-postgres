# GPS Trilateration in PostgreSQL

Reproducible companion code for the blog post **[Solving GPS Trilateration in SQL](https://omarish.com/gps)**.

Every step from the post — converting GPS ephemerides (Keplerian orbital
parameters) to ECEF/WGS84, 2D trilateration with `ST_Buffer`/`ST_Intersection`,
3D grid search on altitude, four-satellite solutions that recover the
receiver's clock bias, and relativistic clock corrections — runs as a
standalone PostgreSQL + PostGIS query.

> Don't use this in production. The post explains why; this repo just makes
> the queries easy to run yourself.

## Quick start

Requires Docker.

```bash
docker compose up -d                       # start PostGIS, auto-loads the ephemeris function
./run.sh sql/01_test_ephemeris.sql         # sanity-check the function
./run.sh sql/02_2d_trilateration.sql       # 2D trilateration (sea-level assumption)
./run.sh sql/03_3d_trilateration.sql       # 3D trilateration via altitude grid search
./run.sh sql/04_clock_bias.sql             # 4-sat fix that also recovers receiver clock bias
./run.sh sql/05_relativity.sql             # full pipeline with relativistic correction
```

To tear down:

```bash
docker compose down -v
```

## Running without Docker

You need PostgreSQL with PostGIS 3+ (for `ST_3DDistance` and EPSG:4978
ECEF support). Load the ephemeris function once, then run any example:

```bash
psql -d yourdb -f sql/00_ephemeris_function.sql
psql -d yourdb -f sql/05_relativity.sql
```

## Files

| File | Section of the post |
| --- | --- |
| [`sql/00_ephemeris_function.sql`](sql/00_ephemeris_function.sql) | Solving IS-GPS-200 in SQL — `st_gps_ephemeris_to_wgs84` |
| [`sql/01_test_ephemeris.sql`](sql/01_test_ephemeris.sql) | Sanity check for the ephemeris function |
| [`sql/02_2d_trilateration.sql`](sql/02_2d_trilateration.sql) | 2D Trilateration |
| [`sql/03_3d_trilateration.sql`](sql/03_3d_trilateration.sql) | Taking it to the third dimension |
| [`sql/04_clock_bias.sql`](sql/04_clock_bias.sql) | What if you don't have an atomic clock? |
| [`sql/05_relativity.sql`](sql/05_relativity.sql) | Einstein and spacetime curvature |

## A few things to know

- `00_ephemeris_function.sql` defines `st_gps_ephemeris_to_wgs84(...)`. The
  Kepler equation `M = E − e·sin(E)` has no closed form, so the function
  uses a recursive CTE to fixed-point iterate 7 times — plenty for GPS-grade
  eccentricities.
- The 3D and 4D queries are grid searches (Cartesian products of
  `generate_series`). They're correct but not fast; real receivers use
  Gauss-Newton + Kalman filtering. The point of the post is *expressiveness*,
  not *efficiency*.
- The 3D queries (`03_…` onward) project everything into **ECEF (EPSG:4978)**
  before calling `ST_3DDistance`, so X/Y/Z are all in meters. The
  illustrative data is sized so the grid search recovers altitude ≈ 500 m
  and (for `04`/`05`) clock bias = +500 ns exactly.
- The satellite data throughout is synthetic — useful for showing the
  algorithms, not real fixes.

## License

MIT.
