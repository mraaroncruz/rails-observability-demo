# How to Use the BillMyCommits Demo

This app demonstrates observability concepts for the RubyConf Thailand 2026 talk: **"If You Didn't Record It, It Didn't Happen"**

## Quick Start

```bash
# 1. Start infrastructure
docker compose up -d

# 2. Setup database
bin/rails db:create db:migrate db:seed

# 3. Run the demo helper
bin/demo
```

## The Demo Script

Use `bin/demo` to run the app in different modes:

```bash
bin/demo              # Show available modes
bin/demo normal       # App works correctly (no bug, no observability)
bin/demo broken       # Bug enabled, no observability (the "dark" debugging experience)
bin/demo metrics      # Bug enabled + Prometheus metrics
bin/demo traces       # Bug enabled + OpenTelemetry traces
bin/demo full         # Bug enabled + full observability stack
bin/demo fixed        # Bug mode but force refresh (shows the "fix")
```

## The Story

**The Scenario**: A user emails saying "my commits aren't showing up on my invoice."

**The Bug**: The app's cache layer trusts GitHub's ETag (304 Not Modified) responses, but doesn't check cache age. Result: users get stale data with no errors.

**The Investigation**:
1. Start with `bin/demo broken` — try to debug with just logs (you can't)
2. Add metrics with `bin/demo metrics` — see 100% cache hit rate (suspicious!)
3. Add traces with `bin/demo traces` — see requests never reach GitHub
4. Use `bin/demo full` — structured logs reveal cache is 47 hours old

## URLs

| Service | URL | Credentials |
|---------|-----|-------------|
| App | http://localhost:3000 | - |
| Grafana | http://localhost:3001 | admin / admin |
| Jaeger | http://localhost:16686 | - |
| Prometheus | http://localhost:9090 | - |

## App Features

| Action | What It Does |
|--------|--------------|
| Dashboard (/) | Shows repos and recent commits |
| "Sync All Repos" | Triggers background job to fetch commits from GitHub |
| "Generate Invoice" | Creates invoice from commits in date range |

## Prometheus Exporter

When running with metrics enabled (`metrics`, `full`, `fixed`, `slow` modes), the demo script automatically starts a **Prometheus exporter** process in the background.

**Why a separate process?** The `prometheus_exporter` gem uses a standalone collector process that aggregates metrics from your Rails app (and any other processes like Sidekiq workers) and exposes them on port 9394 for Prometheus to scrape. This architecture allows multiple Ruby processes to send metrics to a single endpoint, avoiding the complexity of each process running its own HTTP server.

The demo script handles this automatically — it starts the exporter when needed and stops it when you Ctrl+C.

If you need to manually stop a lingering exporter process:
```bash
bin/demo stop-exporter
```

## Environment Variables

The demo script sets these for you, but for reference:

| Variable | Values | Effect |
|----------|--------|--------|
| `OBSERVABILITY_LEVEL` | `none`, `metrics`, `traces`, `logs`, `full` | What observability is enabled |
| `GITHUB_STALE_CACHE` | `true`/`false` | Enable the stale cache bug |
| `GITHUB_MOCK_MODE` | `true`/`false` | Use mock GitHub API (always true for demos) |
| `GITHUB_FORCE_REFRESH` | `true`/`false` | Bypass cache entirely |
| `GITHUB_SLOW_MODE` | `true`/`false` | Add artificial latency |

## Demo Walkthrough

### Act 1: The Problem

**Run: `bin/demo broken`**

This starts the app with the stale cache bug enabled but NO observability tools. You're debugging blind.

1. Visit http://localhost:3000
2. Click "Sync All Repos" — jobs complete successfully
3. Check logs: `tail -f log/development.log` — no errors
4. The system says everything is fine, but commits are stale
5. Try to figure out what's wrong... you can't. There's nothing to see.

**Stop the server (Ctrl+C) before moving to the next step.**

---

### Act 2: The Investigation

#### Step 2a: Add Metrics

**Run: `bin/demo metrics`**

Now we have Prometheus metrics. Same bug, but we can measure things.

1. Visit http://localhost:3000 and click "Sync All Repos"
2. Visit Grafana at http://localhost:3001 (login: admin/admin)
3. Look at the BillMyCommits dashboard
4. Notice: cache hit rate is 100% — we're never calling GitHub!
5. **First clue**: Something is wrong with caching, but we don't know WHY yet

**Stop the server (Ctrl+C) before moving to the next step.**

---

#### Step 2b: Add Traces

**Run: `bin/demo traces`**

Now we have distributed tracing via OpenTelemetry + Jaeger. We can follow requests through the system.

1. Visit http://localhost:3000 and click "Sync All Repos"
2. Visit Jaeger at http://localhost:16686
3. Select service "billmycommits" and click "Find Traces"
4. Click on a trace for "github_service.fetch_commits"
5. See traces end at Redis cache — no HTTP spans to GitHub
6. Check span attributes: `cache.hit: true`, `cache.age_hours: 47`
7. **Second clue**: Cache is 47 hours old but still being used!

**Stop the server (Ctrl+C) before moving to the next step.**

---

#### Step 2c: Full Observability

**Run: `bin/demo full`**

Now we have everything: metrics, traces, AND structured logs.

1. Visit http://localhost:3000 and click "Sync All Repos"
2. Check `log/development.log` — now it's structured JSON
3. Look for `github_cache_hit` events with `cache_age_hours` field
4. You can also correlate logs with traces using `trace_id`
5. **The bug is clear**: GitHub returns 304 Not Modified, we trust it, but cache is 47 hours old

---

### Act 3: The Fix

**Run: `bin/demo fixed`**

This runs with `GITHUB_FORCE_REFRESH=true`, which bypasses the faulty cache logic.

1. Visit http://localhost:3000 and click "Sync All Repos"
2. Check Jaeger — now you'll see HTTP spans to the GitHub API
3. Check logs — you'll see cache misses and fresh data being fetched
4. Fresh data is fetched from GitHub
5. This demonstrates what the fix would look like

---

### Bonus: Slow Mode

**Run: `bin/demo slow`**

Adds artificial latency to API calls. Useful for making traces more visually interesting in Jaeger (the spans are longer and easier to see).

## Troubleshooting

**Docker containers not running?**
```bash
docker compose ps          # Check status
docker compose up -d       # Start them
docker compose logs -f     # Check logs
```

**No data in the app?**
```bash
bin/rails db:seed          # Re-run seeds
```

**Grafana dashboard empty?**
- Make sure you've clicked "Sync All Repos" in the app
- Metrics are only recorded when the app is running with `OBSERVABILITY_LEVEL=metrics` or higher
- The Prometheus exporter must be running (the demo script starts it automatically)
- Check if the exporter is running: `lsof -i :9394`

**Jaeger shows no traces?**
- Traces require `OBSERVABILITY_LEVEL=traces` or `full`
- Click "Sync All Repos" to generate some traces
- Search for service "billmycommits"

**Prometheus exporter won't stop?**
```bash
bin/demo stop-exporter    # Or manually:
pkill -f prometheus_exporter
```
