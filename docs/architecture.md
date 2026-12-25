# NEXUS Architecture

## 1. System Overview

NEXUS is a 4×4 on-chip memory interconnect that connects four requesters to four single-port memory banks. Its crossbar lets requesters access different banks concurrently, so a conflict at one bank need not stall the others. When multiple requesters target the same bank, that bank’s arbiter selects one request to serve. The others remain in their input FIFOs until accepted.

The project will compare fixed-priority and round-robin arbitration to measure how each policy affects throughput, latency, and fairness under contention.

```text
4 requester ports → 4 input FIFOs → address decode → 4×4 request crossbar → 4 banks
                                        │                    ↑                │
                                        └→ 4 bank arbiters ──┘                │
4 response ports  ← requester ID routing ← 4 bank response registers ←────────┘
```

## 2. System Parameters

| Parameter | Value |
|---|---|
| Requesters | 4 |
| Max in-flight transactions per requester | 1 |
| Memory Banks | 4 |
| Capacity per Bank | 16 KiB |
| Total Memory Capacity | 64 KiB |
| Data Width | 32 bits |
| Address Width | 16 bits |
| FIFO Depth | 8 entries |
| Arbitration Policies | Fixed priority, round robin |
| Reset | Synchronous active-high |
| Clock domains | 1 |

## 3. Request Interface

Each requester communicates with the interconnect through
an independent ready/valid interface.

| Signal | Direction | Width | Description |
|---|---|---|---|
| req_valid | Input | 1 | Requester presents a valid request |
| req_ready | Output | 1 | Interconnect can accept a request |
| req_addr | Input | 16 | Byte address of the memory operation |
| req_write | Input | 1 | 1 for write, 0 for read |
| req_wdata | Input | 32 | Write data, ignored during reads |

### 3.1 Request Acceptance

A request is accepted on a rising clock edge when both
req_valid and req_ready are asserted outside reset.

### 3.2 Backpressure

When req_valid is asserted and req_ready is deasserted,
the requester must hold req_valid and the entire request
payload stable until acceptance or reset.

### 3.3 Request FIFO

Each accepted request is stored in its corresponding
eight-entry FIFO as a 49-bit payload consisting of:

- Write enable (1 bit)
- Address (16 bits)
- Write data (32 bits)

## 4. Response Interface

| Signal | Direction | Width | Description |
|---|---|---|---|
| resp_valid | Output | 1 | Interconnect presents a valid response |
| resp_ready | Input | 1 | Requester can accept the response |
| resp_rdata | Output | 32 | Read data, ignored for write acknowledgments |

### 4.1 Response Acceptance

A response is accepted on a rising clock edge when both resp_valid and resp_ready are asserted outside reset.

### 4.2 Backpressure

When resp_valid is asserted and resp_ready is deasserted, the interconnect must hold resp_valid and resp_rdata stable until acceptance or reset.

### 4.3 Write Acknowledgments

Each completed write generates an acknowledgment through the response interface. The requester ignores resp_rdata during write acknowledgments.

## 5. Memory Organization and Address Mapping

### 5.1 Memory Organization

Each of the four single-port banks stores 4,096 words (16 KiB). A bank accepts at most one operation per cycle. A bank request handshake commits a write or samples a read. The response becomes available in the following cycle.

Each bank has one response register holding valid, data and requester ID. A stalled response blocks new requests to that bank. The bank may accept a new request on the edge that consumes the old response.

### 5.2 Address Decoding

| Address Bits | Field | Description |
|---|---|---|
| `[15:4]` | Local row | Selects one of 4,096 words |
| `[3:2]` | Bank ID | Selects one of four banks |
| `[1:0]` | Byte offset | Must be zero for aligned word accesses |

### 5.3 Bank Conflicts

Each bank arbitrates independently among eligible FIFO heads. Unsuccessful requests remain in their respective input FIFOs until granted and accepted.

## 6. Arbitration and Scheduling

### 6.1 Arbitration Eligibility

- FIFO is non-empty
- Requester is not busy
- The FIFO head targets this bank.

### 6.2 Fixed-Priority Arbitration

- CPU > GPU > DMA > Accelerator
- Lower-priority requesters can starve under sustained contention.

### 6.3 Round-Robin Arbitration

- Priority rotates after each successful transfer, skipping ineligible requesters.

### 6.4 Arbitration Pointer Updates

- Each bank’s round-robin pointer advances to the requester following the winner only after a successful bank request handshake. This prevents backpressure from consuming a requester's turn.

## 7. Transaction Tracking and Ordering

### 7.1 Outstanding Transactions

- Eight queued transactions per requester.
- One in-flight transaction per requester.
- 36 maximum outstanding transactions system-wide.

### 7.2 Busy Register

- Set when a bank accepts the request.
- Clear when the requester accepts the response or reset occurs.

### 7.3 Requester Identification

The crossbar attaches a 2-bit requester ID derived from the input port. The bank retains this ID to route the response. The input FIFO does not store it.

### 7.4 Transaction Ordering

- Same requester → In-order execution and completion.
- Different requesters → Independent execution and potentially out-of-order completion relative to each other.

## 8. Reset Behavior

### 8.1 Reset Configuration

- We have a synchronous active-high reset.

### 8.2 Control State Reset

Reset takes priority over transfers. On a rising edge with reset asserted, clear the following to zero.

- FIFO read/write pointers and occupancy counters
- Requester busy bits
- Response valid bits
- Round-robin arbitration pointers

### 8.3 Memory Preservation

- Memory bank contents are preserved.
- FIFO storage and response data registers do not require reset because their contents are invalidated by control logic.

### 8.4 Pending Transactions

- All queued requests, in-flight transactions, and unconsumed responses are discarded.
- Previously committed writes remain in memory.

## 9. FIFO Microarchitecture

### 9.1 FIFO Configuration

The baseline uses `DEPTH = 8` and a 49-bit payload. For `DEPTH >= 2`, each pointer uses `$clog2(DEPTH)` bits and occupancy uses `$clog2(DEPTH + 1)` bits. The baseline needs 3-bit pointers and a 4-bit count.

- Each entry is 49 bits.
    - Address: 16 bits
    - Write enable: 1 bit
    - Write data: 32 bits

### 9.2 Enqueue and Dequeue Conditions

Outside reset, sample handshakes on each rising edge.

- Enqueue on `in_valid && in_ready`. Advance the write pointer only on enqueue.
- Dequeue on `out_valid && out_ready`. Advance the read pointer only on dequeue.
- Increment occupancy for enqueue alone, decrement for dequeue alone and hold otherwise.

### 9.3 Full and Empty Conditions

- Empty when occupancy = 0.
- Full when occupancy equals `DEPTH`.
- Assert `out_valid` whenever nonempty. No dequeue is possible on an empty FIFO’s first enqueue edge.
- Assert `in_ready` when space is available or a dequeue occurs on this edge.

### 9.4 Simultaneous Enqueue and Dequeue

- Both pointers advance and occupancy stays constant.
- Simultaneous enqueue and dequeue are permitted when full, with the receiver obtaining the old head data.

### 9.5 Pointer Wraparound

- Each pointer wraps from `DEPTH - 1` to zero on its next advance. Test both 7 → 0 at depth 8 and 5 → 0 at depth 6.

## 10. Verification Strategy

The following plan covers the FIFO. These tests are planned, not yet run.

### 10.1 Directed Testing

- Reset initialization
- Single enqueue and dequeue
- FIFO fill to capacity
- FIFO drain to empty
- Overflow prevention
- Underflow prevention
- Simultaneous enqueue and dequeue
- Pointer wraparound
- Reset during operation
- Data ordering preservation
Run the boundary tests at depths 8 and 6. At full occupancy, replace the head while draining one entry. Check that the old head exits and the new entry appears exactly once at the tail.

### 10.2 Constrained-Random Testing

| Input | Purpose |
|---|---|
| `in_valid` | Random traffic and bursts |
| `in_data` | Verify data integrity |
| `out_ready` | Simulate downstream backpressure |
| `reset` | Test recovery at different occupancies |

Once stalled, the driver holds `in_valid` and `in_data` stable until acceptance or reset.

### 10.3 Scoreboarding

- Maintain an independent SystemVerilog reference queue.
- Push data on successful enqueue.
- Pop and compare data on successful dequeue.
- Report data mismatches and unexpected dequeues.
- For simultaneous transfers, compare and pop the old head before pushing the new entry.
- Clear the reference queue on reset. End each test by draining with a timeout and checking that both queues are empty.

### 10.4 Assertions

1. Occupancy bounds: Occupancy must never exceed DEPTH.
2. Overflow prevention: When full without a simultaneous dequeue, an enqueue must never occur.
3. Underflow prevention: When empty, a dequeue must never occur.
4. Pointer stability: The write pointer must remain unchanged without a successful enqueue, except during reset.
5. Unless reset intervenes, a stalled output must still assert `out_valid` and present identical `out_data` at the next edge.
6. The read pointer holds without a successful dequeue, except during reset.

### 10.5 Functional Coverage

- Empty, partially full, and full occupancy.
- Enqueue only, dequeue only, both, and neither.
- Read and write pointer wraparound.
- Simultaneous enqueue and dequeue while full.
- Reset during empty, partially full, and full states.
