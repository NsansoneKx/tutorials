# Value at Risk

## Description

This example contains a KX dashboard and a backend showing users how they can gain performance benefits for qsql using GPUs.

** This dashboard requires a considerable server compute we ran on 8 H100 GPUs. In addition to this we need a healthy amout of disk and ram on host. **

## Running locally

### Prerequisites

1. A working kdb-x install in $HOME/.kx
2. A kdb-x license file stored in $HOME/.kx
3. A gpu.li64.so file in $HOME/.kx/mod/kx
4. A working KX dashboards install in $HOME/.kx/dashboards
5. A working PyKX installation with NumPy installed - this is needed for data generation to create a simulated weighted PnL.

All commands are run from this directory unless otherwise specified.

### Generating data

Data is generated using `datagen.q`.

The number of rows in the weighted PnL table will be `(number of scenarios)*(number of positions per day)*(number of days)`

The command below generates data for 3 days.

```shell-session
$ q datagen.q -s 48
q)genData[3]
Generating data for 2025.01.01
Generating data for 2025.01.02
Generating data for 2025.01.03
::
::
::
```

### Starting the backend

Start the backend. This loads the database and some helper functions for use by the dashboard.

```shell-session
$ q backend.q -p 5001 -s 48
```

Note: Port 5001 is referenced by the dashboard to connect to the backend. If you need to change it, modify the port in `connections/gputcabackend.json` too.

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

View the demo 'Value at Risk: GPU V CPU'
