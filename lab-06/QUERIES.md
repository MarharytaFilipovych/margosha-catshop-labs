# Three queries, and what they returned

All three ran in `https://grizik.tech/obs/vmui/` on 16 December 2026, after the deployment of commit `a2d9238`.
Times are Kyiv time. Every query sums over `copy`, because each environment runs two copies and each copy counts only its own requests.
The load was one PowerShell loop, one request at a time: 200 rounds of `GET /cats` and `GET /visits` on each environment, then 5 `GET /error` on integration.

```powershell
foreach ($i in 1..200) { foreach ($e in "integration","prod") { curl.exe -s -o NUL "https://grizik.tech/MarharytaFilipovych/$e/cats"; curl.exe -s -o NUL "https://grizik.tech/MarharytaFilipovych/$e/visits" } }
foreach ($i in 1..5) { curl.exe -s -o NUL "https://grizik.tech/MarharytaFilipovych/integration/error" }
```

## 1. Error rate by environment

```promql
sum by (env) (rate(app_errors_total{student="MarharytaFilipovych"}[5m]))
```

Returned at 15:21: integration `0.0009009` errors per second, prod no series at all.
Integration is almost zero because my `/error` requests had nearly left the 5-minute window.
Prod is not `0` but absent: the counter appears only after the first error in a process, and prod did not have any 500s.

![Error rate by environment](images/error-rate-graph.png)

## 2. p95 latency from my histogram

```promql
histogram_quantile(0.95, sum by (le, env) (rate(app_request_seconds_bucket{student="MarharytaFilipovych"}[5m])))
```

Returned at 15:22, when nobody was visiting: integration `0.000475` s, prod `0.000475` s.
That is 0.95 × 0.5 ms, so the p95 is inside my first bucket and only healthchecks were running: an interpolation, not a measurement.

![p95 table](images/p95-table.png)

Under load, from 15:13 to 15:20, prod peaked at `0.3644` s and integration at `0.3495` s.
Both are in the same `0.1`–`0.5` bucket, so the difference between them is interpolation too.
What is real is that about 5% (integration) and 7% (prod) of the requests were slower than 100 ms at the peak.

![p95 under load](images/p95-graph.png)

## 3. How many requests has each copy served since its deployment?

```promql
sum by (env, copy) (app_requests_total{student="MarharytaFilipovych"})
```

Returned at 15:26: integration `334` and `331`, prod `302` and `299`.
Each integration copy has about 32 more. The counters start at zero when a container starts, and integration was deployed about 5 minutes before prod (the graph shows the restarts at about 15:03 and 15:08).
Docker's healthcheck calls each copy every 10 seconds, and 32 calls is about 5 minutes.
Copy 0 and copy 1 also differ inside each environment: two processes, two counters. 
That is why the platform scrapes one target per copy.

![Requests per copy](images/requests-per-copy-table.png)

![Requests per copy over time](images/requests-per-copy-graph.png)
