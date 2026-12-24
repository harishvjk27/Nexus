# Day 1 — December 24, 2026

## Architecture discussion

- Proposed four requesters and four single-port banks. For 32-bit aligned words, byte addresses use bits [3:2] for the bank and [15:4] for the row.
- Compare fixed priority and round-robin. Discussed starvation and stride-dependent conflicts.
- Allow eight queued requests plus one in flight per requester, up to 36 outstanding system-wide.
- Hold valid and payload stable during stalls. At full occupancy allow enqueue with a successful dequeue. The receiver must see the old head on a same-address collision.

## Setup

The initial standalone Verilator smoke test passed after adding the macOS SDK C++ include path. No design RTL or functional tests yet.

## Next

Draft the transaction contract, including write acknowledgments, response stalls and reset. Sketch the data paths and plan FIFO boundary tests before writing RTL.
