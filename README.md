# NEXUS

A configurable on-chip memory interconnect for studying arbitration, buffering and bank conflicts.

## Getting started

Run `make smoke` with Verilator, GNU Make and a C++ compiler. On macOS the Makefile uses xcrun to locate the SDK headers. The smoke test checks the simulation tools only.

## Layout

- `rtl/` and `tb/` hold synthesizable modules and verification code.
- `sim/` and `scripts/` hold simulation inputs and automation.
- `docs/` tracks architecture decisions and [progress](docs/progress.md).
- `fpga/` and `results/` hold board integration and measured results.
