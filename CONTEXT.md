# Synthetic Sensor Data Platform

A production, ICP-shaped, always-on synthetic sensor data source that TigerData tutorials, workshops, and courses all point to instead of each picking its own one-off dataset.

## Language

**Data Feed**:
The continuously-generating synthetic sensor stream itself — the product being built. Live by definition; if it's not ongoing, it's not the Data Feed.
_Avoid_: dataset, data set

**Archive**:
A bulk-loadable dump of historical readings in the same shape as the Data Feed, used to seed a large hypertable before wiring up live ingestion. Extended forward by a recurring refresh job so it never falls far behind the Data Feed's current point.
_Avoid_: backfill, historical dataset, dump (on its own)

**Flavor**:
A named sensor profile (e.g. manufacturing, energy) the generation engine can be configured to emit. One engine, many flavors — not a separate simulator per profile.
_Avoid_: profile, mode, dataset variant
