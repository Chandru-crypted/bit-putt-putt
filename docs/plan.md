# Plan

### Milestone 1: Custom QSPI Target & 4-Destination Bus

* **What to build:** QSPI slave/target interface (clock/CS sampling, write/read decoding, 2-bit destination address decoding for `TX_IMEM`, `TX_FIFO`, `RX_IMEM`, `RX_FIFO`) and clean clock-domain handshakes/FIFOs into the 60 MHz domain.
* **Exit / Verification gate:** Testbench verifies QSPI writes to all write targets and reads from RX/status targets, with zero dropped words under burst writes.
* **Budget & timing check:** Confirm QSPI logic footprint is small (well under ~1–2K cells) and runs cleanly at target QSPI clock without setup/hold or CDC violations.

### Milestone 2: Core Sequencer & Instruction Architecture

* **What to build:** 16-bit instruction fetch/decode (`SET_DIV`, `CFG_FRAME`, `WAIT_EVT`, `XFER_FRM`, `SET_PC`), shadow-buffered prescaler, 1-lane / 2-lane shifter support, and TX/RX instruction memories.
* **Exit / Verification gate:** Testbench executes `SET_DIV`, `WAIT_EVT` (`FIFO_NE`, pin/timer conditions), `XFER_FRM`, and `SET_PC` loops cleanly with deterministic cycle counts.
* **Budget & timing check:** Check worst-case combinational path through instruction decode, counter compare, and shifter muxing at **60 MHz** (~16.67 ns period), and log baseline cell usage.

### Milestone 3: UART TX

* **What to build:** 1-lane framed UART TX sequence (`[Stop | Data[7:0] | Start]`), baud prescaler setup (e.g., 115,200 baud @ 60 MHz), and TX FIFO empty/wait behavior.
* **Exit / Verification gate:** Testbench and/or logic-analyzer trace confirms accurate start/stop/data bit widths and idle-high behavior across random byte streams and back-to-back frames.
* **Budget & timing check:** Verify baud counter accuracy and confirm UART TX adds minimal logic cells.

### Milestone 4: I2C TX (Controller / Transmitter Side)

* **What to build:** Open-drain pin control (`uio_oe` driving low or releasing to high-Z), 2-lane phase sequences for `START` / `Repeated START` / `STOP`, MSB-first byte shifting, 9th-bit `ACK/NACK` sampling, and `SCL_HIGH` clock-stretch waiting.
* **Exit / Verification gate:** Testbench against a behavioral I2C target model passes writes, repeated starts, stops, ACK/NACK detection, and target clock stretching.
* **Budget & timing check:** Check `SCL`/`SDA` setup and hold timings relative to 60 MHz ticks and verify `uio_oe` never creates drive conflicts.

### Milestone 5: 10 Mbps Ethernet TX

* **What to build:** 60 MHz / 3-cycle (`50 ns` half-bit) timing, 2-lane (`{TX+, TX-}`) or Manchester-encoded TX path, preamble/SFD/IFG handling (and optional serial CRC-32 generation), plus bursty QSPI-to-TX-FIFO feeding.
* **Exit / Verification gate:** Testbench verifies `50 ns` half-bit / `100 ns` bit timing, frame structure, and zero TX FIFO underrun during full-packet bursts.
* **Budget & timing check:** Tightest timing check—verify 60 MHz timing closure, pin toggle behavior (~20 MHz half-bit / 10 MHz bit rate), ~10 ns pad delay margin, and cumulative logic-cell count.

### Milestone 6: UART RX

* **What to build:** Start-bit edge detection, mid-bit sampling via `SET_DIV` / `WAIT_EVT`, serial-to-parallel byte assembly, and push into `RX_FIFO`.
* **Exit / Verification gate:** Testbench (including loopback from Milestone 3 and frames with slight baud offset/jitter) verifies clean byte capture and `RX_FIFO` full/overflow handling.
* **Budget & timing check:** Confirm 60 MHz timing and check updated total cell count.

### Milestone 7: I2C RX (Target / Receiver Side & Read Capture)

* **What to build:** `START` / `Repeated START` / `STOP` detection on `SDA` + `SCL`, MSB-first receive shifting, `ACK/NACK` assertion on bit 9, and `SCL` low hold / clock stretching when `RX_FIFO` is full.
* **Exit / Verification gate:** Testbench from an I2C controller model verifies byte reception, ACK/NACK generation, and backpressure stretching when `RX_FIFO` fills.
* **Budget & timing check:** Verify asynchronous/synchronous edge sampling behavior at 60 MHz and log cell count.

### Milestone 8: 10 Mbps Ethernet RX (Including CRC)

* **What to build:** Edge-synchronized Manchester receiver (e.g., oversampling at 60 MHz), preamble/SFD lock, byte assembly into `RX_FIFO`, and **CRC-32** checking (either in hardware LFSR or host/hardware split, with clear pass/fail status).
* **Exit / Verification gate:** Testbench passes valid frames (CRC match) and catches corrupted/short/bad-CRC frames without dropping bytes or locking up on the next packet.
* **Budget & timing check:** Highest complexity RX milestone—verify 60 MHz timing slack across oversampling, bit recovery, and CRC logic, and ensure cumulative logic cells stay comfortably inside the **~32K** budget.

### Milestone 9: Simultaneous TX + RX Permutation Matrix

* **What to build:** Full dual-core concurrent operation across protocol pairs (e.g., UART TX + UART RX, UART TX + I2C RX, I2C TX + UART RX, Ethernet TX + Ethernet RX, and cross-protocol pairs), plus RP2350 host control and flow pacing.
* **Exit / Verification gate:** Stress testbench runs simultaneous TX and RX traffic continuously—including protocol reconfigurations and FIFO near-full/near-empty transitions—with zero data corruption or deadlocks.
* **Budget & timing check:** Check switching activity, shared bus/pin muxing conflicts, and worst-case timing across the whole chip.

### Milestone 10: Area, Timing & Tapeout Sign-Off

* **What to build:** Final pin map lock (`ui_in`, `uo_out`, `uio`), synthesis/place-and-route area and timing audit, and RP2350 end-to-end test script.
* **Exit / Verification gate:** Clean precheck/synthesis report within the **32-tile (~32K logic cell)** target and **60 MHz** timing constraints, plus full regression test passing.

---

### One Tip to Keep the Gates Fast

Automate a quick **synthesis + cell-count + timing report check** after each milestone so you don't wait until Milestone 10 to discover you're over budget or missing timing—even if a block is still only partially wired, a rough cell estimate at every step keeps surprises small.