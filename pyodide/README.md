# EPyT in the browser (Pyodide)

[Pyodide](https://pyodide.org) runs CPython compiled to WebAssembly in a web
page, and with it EPyT: EPANET 2.3 and EPANET-MSX 2.0 are built into one
WebAssembly library that EPyT loads through cffi, as it loads the DLL on
Windows. Nothing is installed and nothing leaves the browser. It works in
[PyScript](https://pyscript.net) too, which runs on Pyodide.

## Build

Needs the Emscripten version of the Pyodide release (Pyodide 314.0.x:
Emscripten 5.0.3, e.g. `./emsdk install 5.0.3 && ./emsdk activate 5.0.3`).

```bash
bash pyodide/build_libs.sh    # -> epyt/libraries/emscripten/libepanet2.so
bash pyodide/build_wheel.sh   # -> dist/epyt-<version>-py3-none-pyemscripten_2026_0_wasm32.whl
```

`build_libs.sh` takes EPANET and EPANET-MSX at pinned revisions, with two
EPANET-MSX prototypes corrected (WebAssembly traps on a call through a
prototype that does not match the definition). The wheel holds only the
WebAssembly library, since micropip loads every `.so` in a wheel.

## Use

```js
const py = await loadPyodide();
await py.loadPackage(["numpy", "cffi", "micropip"]);
await py.pyimport("micropip").install(WHEEL_URL, { deps: false });
py.runPython(`
from epyt import epanet
d = epanet("Net1.inp")
print(d.getComputedHydraulicTimeSeries().Pressure[:6, 0])
`);
```

`deps=False` skips matplotlib, pandas and XlsxWriter, which EPyT only needs
for plots and Excel files (`py.loadPackage(["matplotlib", "pandas"])` adds
them). `demo.html` is a page to try it: serve the repository folder (any
static server) and open `pyodide/demo.html`.

In the browser, the methods that start other programs (`runEPANETexe`,
`openAnyInp`, `openCurrentInp`) do not work.
