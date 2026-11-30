# Transaction Cost Analysis

## Description

This example contains a KX dashboard and a backend showing users how they can gain performance benefits for as-of joins using GPUs.

## Running locally

### Prerequisites

1. A working kdb-x install in $HOME/.kx
2. A kdb-x license file stored in $HOME/.kx
3. A gpu.li64.so file in $HOME/.kx/mod/kx
4. A working KX dashboards install in $HOME/.kx/dashboards

All commands are run from this directory unless otherwise specified.

### Generating data

This example use the [datagen](https://github.com/KxSystems/datagen/tree/main) module to generate sample data to run against.

Install the datagen module as per the [instructions](https://github.com/KxSystems/datagen/blob/main/docs/install.md)

Generate a persisted database with a day of trading data using the module.

```shell-session
$ q -s 48
q)([getInMemoryTables; buildPersistedDB]): use `kx.datagen.capmkts
q)buildPersistedDB["db"; 20000000; ([start: 2026.01.01; end: 2026.01.02])]
```

### Starting the backend

Start the backend. This loads the database and some helper functions for use by the dashboard.

```shell-session
$ q backend.q -p 5000 -s 48
```

Note: Port 5000 is referenced by the dashboard to connect to the backend. If you need to change it, modify the port in `connections/gputcabackend.json` too.

Leave the backend running while you start the dashboards in a separate terminal.

### Import the dashboard

1. Copy the dashboards into $HOME/.kx/dashboards/data/dashboards

```
$ cp dashboards/* $HOME/.kx/dashboards/data/dashboards
```

2. Copy the connections into $HOME/.kx/dashboards/data/connections

```
$ cp connections/* $HOME/.kx/dashboards/data/connections
```

### Starting dashboards

Start KX dashboards from `$HOME/.kx/dashboards`.

```shell-session
$ cd $HOME/.kx/dashboards
$ q dash.q -u 1 -p 10001
```

Go to http://localhost:10001.

** Modify the port 10001 as needed if it is not available **

View the demo 'TCA: GPU V CPU'

## Run the notebook

Open [TCA.ipynb](../TCA.ipynb) from `KDB-X/Modules/gpu` with the Python 3 kernel.
Follow [Queries in the GPU README](../README.md#queries) to connect to the
container's Jupyter server. After the PyKX bootstrap enables q-first mode, every
code cell runs q in that kernel. The notebook generates an in-memory sample and
uses [analytics.q](analytics.q) for the same calculations as the standalone
backend. It includes CPU/GPU parity checks, repeated timings, and a table of
average markouts and valid observation counts at each horizon.

Set `useGPU:0b` in the notebook to study the CPU path without CUDA. Restart the
kernel before rerunning from the Python bootstrap. The notebook does not open
an IPC port for Dashboards; use the persisted-data and standalone backend steps
above to run the dashboard. That backend has its own data and requires GPU mode.

## Calculation and shared API

`trade` needs `date` (date), `time` (time-of-day), `sym` (symbol), and `price`
(positive finite numeric). Other trade columns are retained. `quote` needs `date`,
`time`, `sym`, `bid`, and `ask`. In-memory datagen returns time-of-day values without
`date`; the notebook adds a sample date. Persisted datagen databases already have
partitions supplying the date.

| Function | Arguments | Result |
|---|---|---|
| `.tca.prepare[d;gpuEnabled]` | Non-null date atom; boolean atom | Null; prepares sorted midpoint quotes in `q`, and GPU quote keys in `Q` when enabled. Resets `latencies`. Call after changing the data. |
| `fcpu[sy]` | Symbol atom | Trade table for the prepared date and symbol, original execution timestamps, and fractional markouts `t0` through `t49`. |
| `fgpu[sy]` | Symbol atom | Same schema using GPU as-of joins; errors if GPU mode was not prepared. |
| `calcLatency[s;p]` | Symbol atom; `CPU` or `GPU` symbol | Markout table plus `date`, `hour`, and per-query `queryLatency` (timespan). Rejects other modes. |

The `.tca.midAt` and `.tca.run` functions are internal helpers. For example, after
loading data and `analytics.q`:

```q
.tca.prepare[2026.01.02;0b]
fcpu first exec sym from trade
calcLatency[first exec sym from trade;`CPU]
```

Each horizon uses the most recent midpoint at or before execution time plus
`10*h` milliseconds. The raw return is `(mid-price)%price`. All horizons are
multiplied by the **original** `signum` of the raw zero-horizon return. This fixes
the previous backend's mutation of `t0` before later columns used its sign.
The result matches the dashboard's spread-capture convention, not an order-side
implementation-shortfall metric. An initial return of zero makes the signed
curve zero wherever the midpoint exists. Multiply by 10,000 for basis points.

No matching preceding quote produces a null. Quotes carry forward without a
freshness limit; an empty quote table produces nulls for every horizon. An unknown
symbol returns an empty table with the markout schema. Invalid prices raise an
error. `latencies` records each successful call's mode, symbol, and elapsed time.

GPU execution keeps quote join keys resident and uploads only the trade probe
keys at each horizon. Midpoints are returned to CPU for arithmetic. Timings include
these transfers and exclude initial quote preparation. This is a mixed-residency
example, not a fully GPU-resident calculation or a claimed speedup.
