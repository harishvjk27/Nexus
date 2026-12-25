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

## Day 1 closeout

- Completed all ten sections of the [baseline architecture](architecture.md), including the data path sketch, transaction contract, reset rules and FIFO verification plan.
- Key distinction learned: FIFO acceptance queues a request, bank acceptance sets busy and response acceptance clears busy. A stalled bank response must retain its destination and data.
- Review findings addressed: the FIFO holds 49 bits per entry, wraparound depends on depth, and output stability needs an explicit assertion. No RTL bugs have been observed because implementation has not started.
- Passed the Verilator toolchain smoke test. No functional, coverage or performance results yet.
- Schedule: Day 1 scope complete. The December 24 start is two days behind the revised December 22 plan.
- Day 2: independently design and write the synchronous FIFO. Check reset, stalls, ordering, simultaneous full replacement and wraparound at depths 8 and 6. Confirm old-head behavior on a same-address transfer.
- Later: extend the FIFO test plan to system-level checks for arbitration, response routing and memory ordering.
