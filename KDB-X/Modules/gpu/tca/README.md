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
