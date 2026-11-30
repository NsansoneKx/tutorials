# 🚀 KDB-X GPU Acceleration Tutorials

GPU Acceleration is a new offering of KDB-X that ships the `gpu` module as a first-class, production-ready capability.

**Note: this requires an additional GPU license - please email devrel@kx.com for an evaluation request if you don't already own one**

This folder contains concise, step-by-step tutorials designed to help developers optimize performance that otherwise can be the source of CPU bottlenecks, accelerating various table and analytical operations.

The [GPU module](https://code.kx.com/kdb-x/modules/gpu/introduction.html) provides a number of APIs allowing users to build KDB-X workloads which can leverage GPU computing for specific operations:
- As-Of Joins: `aj`
- Sorts and Searches: `iasc`, `asc`, `xasc`, and `bin`
- Functional `selects` including binary operations, whereclause and group by aggregations

The full API reference can be found on the [GPU reference card](https://code.kx.com/kdb-x/modules/gpu/reference.html)

## 📖 Tutorials

### [Accelerating as-of joins](asOfJoins.ipynb)

### [Sorting data in-memory and on-disk](Sorting.ipynb)

### [Transaction Cost Analysis (TCA)](TCA.ipynb)

### [Value at Risk (VaR)](VaR.ipynb)

## Running a KDB-X GPU Application

### Prerequisites

The following are required to run a KDB-X GPU application in a CUDA configured environment:
1. A working KDB-X install in `$HOME/.kx`
2. A KDB-X license file stored in `$HOME/.kx` (`gpu` flagged license is required)
3. A `gpu.li64.so` file in `$HOME/.kx/mod/kx`

To learn more about the configuration for a KDB-X CUDA environment, read about the GPU Setup here: [GPU Enabled Environment for KDB-X](https://code.kx.com/kdb-x/modules/gpu/quickstart/gpu-env.html)

### Building

All below commands are run from within the top level of this tutorial (`tutorials/KDB-X/Modules/gpu`).

In order to walk through some of the examples, we first want to build a docker image to isolate a CUDA software environment.

The image can be built by running:

```bash
docker build -f Dockerfile -t kdbxgpu .
```

#### Running

We can now run a docker container hosting our tutorial notebooks - use the following commands to start them up:

**Sorting.ipynb**
```bash
docker run --rm -it -p 8888:8888 --gpus all -v $HOME/.kx:/app/.kx -v .:/app/example kdbxgpu Sorting.ipynb
```
**asOfJoins.ipynb**
```bash
docker run --rm -it -p 8888:8888 --gpus all -v $HOME/.kx:/app/.kx -v .:/app/example kdbxgpu asOfJoins.ipynb
```
**TCA.ipynb**
```bash
docker run --rm -it -p 127.0.0.1:8888:8888 --gpus all -v $HOME/.kx:/app/.kx -v .:/app/example kdbxgpu TCA.ipynb
```
The notebook generates trades and quotes in memory using `kx.datagen.capmkts`.
Install that module in the mounted KDB-X installation using the
[datagen installation instructions](https://github.com/KxSystems/datagen/blob/main/docs/install.md).
For the standalone KX Dashboard backend, see the [TCA guide](tca/README.md).

**VaR.ipynb**
```bash
docker run --rm -it -p 8888:8888 --gpus all -v $HOME/.kx:/app/.kx -v .:/app/example kdbxgpu VaR.ipynb
```

#### Queries

Connect to the Jupyter server in the running container before executing cells:

1. In a browser, open `http://localhost:8888/lab/tree/<notebook_name>.ipynb` and select **Python 3 (ipykernel)**.
2. In VS Code, open the notebook, choose **Select Kernel → Existing Jupyter Server**, enter `http://127.0.0.1:8888`, and select the server's **Python 3** kernel. This requires the [Jupyter extension](https://marketplace.visualstudio.com/items?itemName=ms-toolsai.jupyter). Selecting a local Python environment runs the code on your host instead of in the container.

Jupyter starts in `/app/example`, the mounted `KDB-X/Modules/gpu` directory.
PyKX runs q inside the selected Python kernel, with access to the container's CUDA
environment and the KDB-X installation mounted at `/app/.kx`. The notebook does
not need to launch a separate q server or connect over IPC.

TCA and VaR begin with the following Python bootstrap, then use plain q in every
remaining code cell:

```python
import pykx as kx
kx.util.jupyter_qfirst_enable()
```

Run the cells in order. To rerun the entire notebook, restart the kernel first so
the Python bootstrap runs before q-first mode is enabled. All data generation,
analytics, checks, and timing summaries run in q. See the
[PyKX q-first documentation](https://code.kx.com/pykx/4.0/examples/jupyter-integration.html#q-first-mode).

For a q terminal, use `docker exec -it <docker_container_id> /bin/bash`, then run
`q` from `/app/example`. Skip the Python bootstrap and copy the q cells into that
session. This starts an independent session with its own data.

To learn more about KDB-X modules, visit [KDB-X Module Management](https://code.kx.com/kdb-x/modules/module-framework/overview.html).

Happy coding! 🎯
