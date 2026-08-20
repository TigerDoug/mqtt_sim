# PRD: Synthetic Sensor Data Platform

> Status: **grilled draft** — sharpened via a `/grill-with-docs` session (see `CONTEXT.md` for glossary, `docs/adr/` for the decisions that were hard enough to reverse to write down). Scoped through v2 design intent; not yet reviewed against actual implementation.

## 1. Problem statement

Every TigerData tutorial, workshop, and course needs example data, and right now everyone picks their own. That search keeps failing the same way:

- **Wrong shape for the ICP.** The team evaluated a real animal-conservation sensor dataset (6.1M rows, 1900–2025) as a candidate. Its distribution is wildly uneven — ~50 rows/year in 1900, ~150K rows/year by 2025 — because sampling technology changed over 125 years. That's a realistic dataset, but it's not a realistic *chunking* example: nobody in TigerData's ICP (industrial/IoT sensor operators) shows up with 126 years of exponentially-accelerating data. Public options considered and rejected for similar reasons: NYC Open Data (bikes/traffic), German public transit, F1 telemetry, NASA feeds (rate-limited), earthquake records.
- **Not live.** Most public datasets are static dumps. TimescaleDB tutorials want to demonstrate real-time ingestion, not just "load a CSV once."
- **Not reusable.** Different tutorials use different one-off datasets, so nothing builds on anything else. As the team starts assembling multi-tutorial *courses* (e.g. "Fundamentals of TimescaleDB"), that inconsistency compounds.

The team's conclusion: stop searching for a dataset and build one. A synthetic, ICP-shaped, continuously-streaming **data feed** — not a dataset — that TigerData fully controls, can be shaped to any teaching scenario, and never runs out.

Doug already built a rough version of this for an MQTT workshop: an MQTT broker on his personal AWS account, streaming synthetic manufacturing sensor readings (this repo). It works, but was explicitly built as a "does this even work" prototype, not a production design. This PRD scopes the production version.

## 2. Scope: v1 vs. v2

**v1 is internal-only, and short-lived by design.** It's the headless feed — productionized broker, historical archive, refresh job, real TLS/auth, hosted in TigerData's AWS org — used by TigerData tutorial authors internally to build and validate tutorials/courses against. It is **not** handed to external learners. v1 explicitly does not include a web dashboard, self-serve signup, API-key issuance, or HubSpot gating; those are v2, per Matty's "let's build it first." The exit criteria for v1 is qualitative, not a metric or a deadline: once the feed has proven itself internally (reliable enough to build a real tutorial against, e.g. the Fundamentals course in §8), the team moves to v2 — the intent is not to run v1 as a long-term arrangement, it's a validation step on the way to the gated public release.

Deferring the gated product doesn't mean deferring the *design* of the seam it plugs into: v1 issues a **distinct broker identity per consumer** (even though provisioning is manual — someone hands out a username/password by hand) rather than one shared secret like the prototype, and archive access is served via a token/link rather than an ad hoc file handoff. That way, shipping self-serve issuance later is "automate handing out the same kind of identity," not "redesign auth." See [ADR-0001](./docs/adr/0001-per-identity-broker-auth-from-v1.md).

## 3. Goals

- **One reference data feed, reused everywhere.** A single, consistent, ICP-realistic (industrial/manufacturing sensor) source that every tutorial, workshop, and course points to, instead of each one picking its own dataset.
- **Live by default.** Continuously-ingesting stream, not a static download — tutorials should be able to show real ingestion happening, and the feed should never go stale or run dry.
- **A historical-backfill story, not just a trickle.** A learner should be able to stand up a large, multi-year hypertable (loaded from an archive) *and* wire it to the live stream, so both "big historical dataset" and "real-time ingestion" scenarios are covered by the same feed.
- **Signals that look real.** Bounded random-walk drift plus occasional step changes, ramps, and spikes — not naive uniform/normal noise. (Doug and Matty both flagged that pure random generation reads as obviously fake.)
- **Configurable "flavors."** One generation engine that can be pointed at different sensor profiles (e.g. manufacturing vs. energy) rather than one hardcoded machine. v1 ships the manufacturing flavor only (hardening what the prototype already has) — the engine should make adding a second flavor later straightforward, but building one out now is scope the core productionization work doesn't need yet.
- **Support advanced chunking/rechunking tutorials.** Anastasiia's point: changing `chunk_interval` isn't retroactive, so demonstrating "chunks coexisting" needs a large, already-ingested hypertable to rechunk against — this feed needs to be able to produce that scale on demand.
- **Production-grade hosting.** Out of Doug's personal AWS account and into TigerData's AWS org. Repo moved into the TigerData GitHub org and made private (per Matty's standing preference for how these projects should default).
- **Access gating, eventually.** Tied to a TigerData/Tiger Cloud account — both to protect the feed from abuse/overload and because requiring signup has marketing-lead value. Explicitly **not** a v1 goal (see §2); v1 only needs the per-identity groundwork that gating will later plug into.

## 4. v2: gated public release (design intent, not built in v1)

v2 is what v1 is explicitly *not*: the point where the feed goes from internal-only (§2) to something external learners connect to. Design intent, captured now so v1's auth groundwork (ADR-0001) is built toward the right target:

- **Gating mechanism: a HubSpot form, not a Tiger Cloud account requirement.** Doug's original pitch was requiring an actual Tiger Cloud account (stronger lead signal, but real integration work against Tiger Cloud's account APIs). The simpler path — a HubSpot form capturing name/email, independent of whether the person has a Tiger Cloud account at all — ships faster and still captures the lead. Requiring a real account can be a later escalation if the simpler gate doesn't deliver lead quality.
- **Key delivery is automated from the start.** Submitting the form triggers a webhook that generates and emails a credential immediately — no human in the loop. This is exactly the payoff ADR-0001 was built for: v1 already issues per-identity credentials by hand, so v2 just automates *how* an identity gets created, not the identity model itself.
- **Web dashboard serves two jobs at once.** (1) The landing page after form submission — shows the person their issued key and connection info. (2) A live-data viewer — current values/recent history from the feed, so a learner can visually confirm data is flowing before/while wiring up their own ingestion. It is not an analytics tool and not TigerData's internal ops dashboard — those are different, out-of-scope products.

## 5. Data model

Two shapes were discussed, and the PRD should support illustrating both in tutorials rather than picking only one:

1. **Flat table** — one row per reading, all fields inline (tag, value, unit, timestamp, machine/device identifier). This is what the current prototype does.
2. **Readings + metadata tables** — a sensor-readings hypertable joined to a separate device/asset metadata table by ID. Matty raised this explicitly as a distinction worth teaching ("do you have another table with the meta, and how do you connect to that... versus just shoving everything into one").

The generation engine should be able to emit either shape from the same underlying signal generation, since which one a given tutorial uses is a teaching choice, not a data-availability constraint.

## 6. Architecture

**Live generator + broker.** Evolves the current `simulator.py` + Mosquitto setup:
- Configurable tag sets / "flavors" instead of one hardcoded machine.
- Realistic signal generation (drift + step changes + ramps + spikes), not uniform noise.
- Real auth and TLS, replacing the prototype's shared hardcoded passwords and plaintext MQTT.
- Rate limiting keyed on identity, not source IP: each per-identity credential gets a capped number of concurrent connections. Only the generator publishes (at a fixed cadence), so the risk to guard against is runaway *connections* from one identity, not publish-rate flooding. IP-based limiting was considered and rejected — it false-positives when multiple learners share a NAT (corporate network, conference wifi).

**Historical archive.** A bulk-loadable dump — Matty's "big glob of crap from an S3 bucket" — representing **10 years by default** (configurable per tutorial) of the same synthetic shape as the live feed, so a learner can load it into a hypertable and then wire up live ingestion on top. It's **independently generated by the same engine/parameters as the live feed, not recorded from it** — a batch run produces the default 10 years of backdated history immediately, rather than requiring a recorder to have been running since day one (see [ADR-0002](./docs/adr/0002-archive-is-regenerated-not-recorded.md)). An hourly systemd-timer/cron job (§7) re-runs generation up to "now," so the gap between "archive's last row" and "live stream's first row" stays small and predictable when someone loads both. Without this, the gap grows unbounded and every tutorial has to explain away a multi-day hole in the data. This trades perfect byte-for-byte continuity for immediate availability of deep history — acceptable for a teaching tool where the data needs to look plausible, not be forensically identical.

**Chunking/rechunking demo path.** Advanced tutorials need a large, already-ingested hypertable available to rechunk against — this is a distinct need from the live trickle feed and should be treated as its own scenario, likely served from the same historical-archive mechanism at larger scale.

## 7. Infra & hosting

- Move off Doug's personal AWS account into the TigerData AWS org; move the repo into the TigerData GitHub org and make it private.
- **Decision: plain EC2, not a container platform.** Doug's hands-on experience was that EC2 was substantially easier than the ECS path he also tried. Considered going straight to ECS/Fargate for scale headroom instead, since this feed serves *all* tutorials indefinitely rather than one-off workshops — but that traffic is spread across time zones and whenever someone happens to be reading docs, not concentrated into live-event spikes, so it's actually a *lower* concurrency profile than a scheduled workshop, not higher. A single small instance running Mosquitto comfortably handles that. The broker's hosting substrate is also invisible to consumers (still just an MQTT endpoint either way), so moving to a container platform later, if a real scale trigger ever shows up, is a redeploy, not a redesign — unlike the auth model (§2/ADR-0001), which is why that one got the future-proofing treatment and this one didn't.
  - Broker runs as a systemd service; the archive-refresh job (§6) runs as a systemd-timer or cron job on the same instance.
- Security gaps in the prototype that the production version must not repeat: shared hardcoded MQTT passwords, security group open to `0.0.0.0/0` on both SSH and MQTT, no TLS.

## 8. Rollout tie-in

This feed's first real consumer is likely the "Fundamentals of TimescaleDB" course being scoped on the same call — built around three core primitives (hypertables, compression, CAGs), starting from the existing two quickstarts rewritten as a concept-then-hands-on learning path. Having one consistent, always-available data feed is what makes a *course* (vs. a pile of unrelated tutorials) coherent: each lesson builds on the same data instead of re-introducing a new dataset every time.

## 9. Appendix: current state (`mqtt_sim` prototype, as of this PRD)

For reference — this is the baseline being superseded, not design guidance:

- Single-file generator (`simulator.py`) publishing 10 hardcoded manufacturing tags (temperature, pressure, vibration, motor speed, power consumption, humidity, machine status, bearing temperature, hydraulic oil temp, production rate) once per second over MQTT, via bounded random-walk drift (not a real distribution model, no step changes/ramps/spikes).
- Delivery via Mosquitto broker + Docker Compose, deployed to a manually-provisioned EC2 instance via a raw AWS CLI script (no IaC).
- Auth is two shared hardcoded MQTT passwords; no TLS; security group opens SSH and MQTT to `0.0.0.0/0`.
- No historical backfill or archive — only live generation.
- No database integration (no MQTT→Postgres/TimescaleDB bridge, no hypertable setup).
- No web UI, dashboard, or API.
- No config for tag sets, "flavors," or publish frequency — changing behavior means editing code.
- The prototype's own deployment doc already flags TLS, a visualization dashboard, and multi-machine/namespace scaling as known gaps.
