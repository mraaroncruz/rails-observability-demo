# BillMyCommits - Observability Demo

A Rails application demonstrating the three pillars of observability: **Metrics**, **Traces**, and **Logs**.

Created for RubyConf Thailand 2026 talk: **"If You Didn't Record It, It Didn't Happen: Practical Observability for Rails"**

**Created by:** [Square Bracket](https://squarebracket.io)
**Live App:** [billmycommits.com](https://billmycommits.com)

## What is BillMyCommits?

BillMyCommits is a service that turns GitHub commits into invoices. Users connect their GitHub account, we sync their commits, categorize the work, and generate invoices for billing clients.

### The Bug

This demo includes an intentional bug to demonstrate observability in action:

> **Incident:** "I pushed commits yesterday but they're not showing up on my invoice."

**Root cause:** A stale cache bug that serves old data without errors. The cache layer + GitHub API interaction causes stale commits to be returned even when new commits exist.

## Prerequisites

- **Ruby 3.3.6+** (`ruby -v`)
- **Docker & Docker Compose**
- **Bundler** (`bundle -v`)

## Quick Start

```bash
# 1. Install dependencies
bundle install

# 2. Start infrastructure (Postgres, Redis, Prometheus, Grafana, Jaeger, Loki)
docker compose up -d

# 3. Setup database
bin/rails db:create db:migrate db:seed

# 4. Run the demo
bin/demo              # Show available modes
bin/demo full         # Run with all observability enabled
```

## Demo Modes

The `bin/demo` script provides different modes to demonstrate observability:

```bash
bin/demo normal       # No bug, no observability
bin/demo broken       # Bug enabled, no observability (the "dark" experience)
bin/demo metrics      # Bug + Prometheus metrics
bin/demo traces       # Bug + OpenTelemetry traces
bin/demo logs         # Bug + Structured logs
bin/demo full         # Bug + all three pillars
bin/demo fixed        # Shows the fix in action
bin/demo slow         # Extra latency for dramatic traces
```

The script automatically:
- Checks Docker services are running
- Sets up the database if needed
- Starts the Prometheus exporter when needed
- Cleans up when you Ctrl+C

## The Three Pillars of Observability

### 1. Metrics (Prometheus + Grafana)

**What it shows:**
- Cache hit/miss rates
- API call patterns
- Cache age over time

**Access:** http://localhost:3001 (Grafana, login: admin/admin)

**Key metrics:**
- `ruby_github_cache_hits_total` - Total cache hits
- `ruby_github_cache_misses_total` - Total cache misses
- `ruby_github_cache_age_hours` - Age of cached data
- `ruby_github_api_calls_total` - API calls made

**What you'll discover:** 100% cache hit rate with no API calls (suspicious!)

### 2. Traces (OpenTelemetry + Jaeger)

**What it shows:**
- Execution flow across services
- Which code paths execute
- Operation latency

**Access:** http://localhost:16686 (Jaeger)

**What you'll discover:** Requests never reach GitHub API, cache validation is skipped

### 3. Logs (Semantic Logger + Loki)

**What it shows:**
- Structured event data
- Queryable log fields
- Timeline of operations

**Access:** http://localhost:3001 → Explore → Loki datasource

**Query examples:**
```
{job="rails"}                                    # All logs
{job="rails", event="github_cache_hit"}          # Cache hits only
{job="rails", name="CommitSyncJob"}              # Job logs only
```

**Key log events:**
```json
{"event": "commit_sync_started", "repository_id": 1, ...}
{"event": "github_cache_hit", "cache_age_hours": 3.5, "validated_with_api": false, ...}
{"event": "commit_sync_completed", "commits_synced": 10, ...}
```

**What you'll discover:** `cache_age_hours: 3.5` and `validated_with_api: false` - the smoking gun!

## Service URLs

| Service | URL | Credentials | When Available |
|---------|-----|-------------|----------------|
| App | http://localhost:3000 | - | Always |
| Grafana | http://localhost:3001 | admin / admin | metrics, logs, full modes |
| Jaeger | http://localhost:16686 | - | traces, full modes |
| Prometheus | http://localhost:9090 | - | metrics, full modes |
| Prometheus Exporter | http://localhost:9394/metrics | - | metrics, full modes |

## Architecture

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│   Rails     │────▶│   Redis     │────▶│  GitHub     │
│   App       │     │   Cache     │     │  API (mock) │
└─────────────┘     └─────────────┘     └─────────────┘
       │
       ▼
┌─────────────┐
│ Solid Queue │ (background sync)
└─────────────┘
```

## Failure Modes

| Variable | Default | Effect |
|----------|---------|--------|
| `GITHUB_MOCK_MODE` | `true` | Use mock GitHub API |
| `GITHUB_STALE_CACHE` | `false` | Simulate stale cache scenario |
| `GITHUB_SLOW_MODE` | `false` | Add latency to API calls |
| `GITHUB_FORCE_REFRESH` | `false` | Bypass cache TTL |

**To simulate the incident:**
```bash
GITHUB_STALE_CACHE=true OBSERVABILITY_LEVEL=full bin/rails server
```

## Observability Levels

| Level | What's enabled |
|-------|----------------|
| `none` | Just Rails logs (default) |
| `metrics` | Prometheus metrics |
| `traces` | OpenTelemetry + Jaeger |
| `logs` | Semantic Logger (structured JSON) |
| `full` | All of the above |

**Progressive demo** (use `bin/demo` for the easy way):
```bash
bin/demo broken       # Step 1: No observability — the "dark" experience
bin/demo metrics      # Step 2: Add metrics — see 100% cache hit rate
bin/demo traces       # Step 3: Add traces — see cache.age_hours: 47
bin/demo full         # Step 4: Full stack — structured logs reveal the bug
```

## Observability Stack

| Service | Port | Purpose |
|---------|------|---------|
| PostgreSQL | 5432 | Database |
| Redis | 6379 | Cache |
| Prometheus | 9090 | Metrics |
| Grafana | 3001 | Dashboards (admin/admin) |
| Jaeger | 16686 | Traces |

## Demo Flow

1. **Show the problem**: User says commits aren't showing up
2. **Try logs**: No errors visible (`tail -f log/development.log`)
3. **Add metrics**: Cache hit rate is 100% — suspicious!
4. **Add traces**: Requests never reach GitHub API
5. **Add structured logs**: Cache age is 47 hours despite "valid" ETag
6. **The fix**: Check cache age, not just ETag validation

## Key Files

- `app/services/github_service.rb` — Caching logic with the bug
- `app/services/metrics.rb` — Prometheus metrics wrapper
- `app/jobs/commit_sync_job.rb` — Background sync job
- `config/initializers/prometheus.rb` — Prometheus setup
- `config/initializers/opentelemetry.rb` — OpenTelemetry setup
- `config/initializers/semantic_logger.rb` — Structured logging setup
- `config/grafana/provisioning/dashboards/billmycommits.json` — Pre-built dashboard

## Cleanup

**Stop services:**
```bash
docker compose down
```

**Remove all data:**
```bash
docker compose down -v
```

**Clear logs:**
```bash
> log/development.log
```

## Learning Resources

- **Rails Semantic Logger:** https://logger.rocketjob.io/
- **OpenTelemetry Ruby:** https://opentelemetry.io/docs/languages/ruby/
- **Prometheus Ruby Client:** https://github.com/prometheus/client_ruby
- **Grafana Loki:** https://grafana.com/oss/loki/

## Documentation

- **[HOWTO.md](HOWTO.md)** — Complete step-by-step guide for running the demo

---

**Built with ❤️ by [Square Bracket](https://squarebracket.io)**
