# 16-Bit Hardware FSM Sequencer ISA & Protocol Reference

## 1. Architecture Overview

Instead of a traditional Program Counter (`PC + 1`) and jump instructions, each core is a **32-state hardware Finite State Machine** (`S0`–`S31`). Every 16-bit word in instruction memory is a state descriptor that executes an action and resolves `next_state = guard ? NEXT_T : NEXT_F` in zero extra cycles.

### Internal Core Registers

* **`STATE` (5-bit):** Current FSM state index (`0..31`), initialized to `S0` on reset.
* **`DIV_REG` (12-bit):** Clock cycles per bit, half-bit, or phase tick (`1..4095`).
* **`FRM_CNT` (8-bit):** Remaining bits/phases in a frame (`0..255`), decremented automatically by `XFER_FRM` and `XFER_BIT`.
* **`MODE_REG` (4-bit):** Protocol flags:
  * **`DUAL_LANE` (`bit 0`):** `0` = 1 pin, `1` = 2 coordinated pins (`{tx_p, tx_n}` or `{SCL, SDA}`).
  * **`OPEN_DRAIN` (`bit 1`):** `0` = push-pull, `1` = `0` drives low, `1` releases Hi-Z.
  * **`IDLE_HIGH` (`bit 2`):** Default pin level when parked (`1` for UART/I2C/CAN, `0` for 10BASE-T).
  * **`EDGE_SYNC` (`bit 3`):** Enables hardware Digital PLL (DPLL) phase-reset on pin transitions for clock recovery.

---

## 2. 16-Bit Instruction Word Formats

### Format A: Configuration Word (`Bit [15] == 0`)

*Updates a setup register or drives a fixed static pin state, then steps unconditionally to `STATE + 1`.*

| Bit `[15]` | Bits `[14:12]` (`CFG_OP`) | Bits `[11:0]` (`IMM12`) | Behavior |
| :--- | :--- | :--- | :--- |
| **`0`** | **`000` (`SET_DIV`)** | `DIV[11:0]` (`1..4095`) | Sets `DIV_REG = DIV` (cycles per tick/bit). |
| **`0`** | **`001` (`CFG_FRM`)** | `[11:8] MODE`, `[7:0] LEN` | Loads `MODE_REG` and sets `FRM_CNT = LEN`. |
| **`0`** | **`010` (`DRV_PIN`)** | `[11:2] TICKS`, `[1:0] PINS` | Holds `PINS` (`2-bit` value) for `TICKS * DIV_REG` cycles. |

### Format B: FSM Transition Word (`Bit [15] == 1`)

*Executes an I/O step, evaluates a 1-bit `GUARD`, and transitions to `NEXT_T` or `NEXT_F`.*

| Bit `[15]` | Bits `[14:13]` (`ACT`) | Bits `[12:10]` (`GUARD`) | Bits `[9:5]` (`NEXT_T`) | Bits `[4:0]` (`NEXT_F`) |
| :--- | :--- | :--- | :--- | :--- |
| **`1`** | **`00` (`IDLE`)** | 3-bit Guard (`0..7`) | `0..31` | `0..31` |
| **`1`** | **`01` (`XFER_FRM`)** | 3-bit Guard (`0..7`) | `0..31` | `0..31` |
| **`1`** | **`10` (`XFER_BIT`)** | 3-bit Guard (`0..7`) | `0..31` | `0..31` |
| **`1`** | **`11` (`SAMPLE_CHK`)** | 3-bit Guard (`0..7`) | `0..31` | `0..31` |

### Guard Condition Table (`Bits [12:10]`)

| Code | Mnemonic | Evaluates `True` When... |
| :--- | :--- | :--- |
| **`000`** | `ALWAYS` | Unconditionally true (`1`). |
| **`001`** | `FIFO_NE` | TX FIFO has data (or RX FIFO is not full). |
| **`010`** | `CNT_NZ` | `FRM_CNT > 0` (more bits/steps left in current frame). |
| **`011`** | `BUS_OK` | Driven TX level matches sampled RX pin (`!(TX == 1 && RX == 0)`). |
| **`100`** | `ACK_LOW` | Sampled `SDA` pin is `0` (I2C ACK). |
| **`101`** | `SCL_HIGH` | Sampled `SCL` pin is `1` (target released I2C clock stretch). |
| **`110`** | `BUS_IDLE` | 11 consecutive recessive bits observed (`11 * DIV_REG` cycles). |
| **`111`** | `EDGE_DET` | Transition detected on RX pin (`1->0` or differential edge). |

---

## 3. Protocol State Tables

### A. UART TX (`60 MHz` -> `115,200` Baud, `8N1`)

*RP2350 pushes 10-bit frames (`start=0`, `data[7:0]`, `stop=1`) into TX FIFO.*

| State | Word Type | Action / Config | Guard | `NEXT_T` | `NEXT_F` | What Happens |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`S0`** | Config | `SET_DIV 521` | *(auto)* | `S1` | — | `521` cycles/bit (`115.2k` baud @ `60 MHz`). |
| **`S1`** | Config | `CFG_FRM len=10, IDLE_HIGH` | *(auto)* | `S2` | — | 10-bit frame, single lane, line parks at `1`. |
| **`S2`** | FSM | `IDLE` | `FIFO_NE` | `S3` | `S2` | Park line high (`S2 -> S2`) until TX FIFO has data. |
| **`S3`** | FSM | `XFER_FRM` | `ALWAYS` | `S2` | `S2` | Shift all 10 bits out, then return to `S2`. |

---

### B. I2C Master TX Byte + Clock Stretch + ACK Check (`60 MHz` -> `100 kHz`)

*Uses `DUAL_LANE` (`{SCL, SDA}`) with `OPEN_DRAIN` enabled.*

| State | Word Type | Action / Config | Guard | `NEXT_T` | `NEXT_F` | What Happens |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`S0`** | Config | `SET_DIV 300` | *(auto)* | `S1` | — | `300` cycles per half-clock (`5 us` high/low). |
| **`S1`** | FSM | `IDLE` | `FIFO_NE` | `S2` | `S1` | Wait for byte to transmit in TX FIFO. |
| **`S2`** | Config | `DRV_PIN {SCL=1,SDA=0}, ticks=1` | *(auto)* | `S3` | — | Drive `START` condition (`SDA` drops while `SCL=1`). |
| **`S3`** | Config | `CFG_FRM len=16, DUAL+OD` | *(auto)* | `S4` | — | 8 data bits = 16 half-clock `{SCL,SDA}` phases. |
| **`S4`** | FSM | `XFER_FRM` | `ALWAYS` | `S5` | `S5` | Shift out all 8 data bits. |
| **`S5`** | Config | `DRV_PIN {SCL=1,SDA=1}, ticks=1` | *(auto)* | `S6` | — | Release `SDA` (Hi-Z) and raise `SCL` for 9th ACK bit. |
| **`S6`** | FSM | `IDLE` | `SCL_HIGH` | `S7` | `S6` | Stall (`S6 -> S6`) if target stretches clock (`SCL=0`). |
| **`S7`** | FSM | `SAMPLE_CHK` | `ACK_LOW` | `S8` | `S9` | Sample `SDA`: `0` (**ACK**) -> `S8`, `1` (**NACK**) -> `S9`. |
| **`S8`** | Config | `DRV_PIN {SCL=0,SDA=1}, ticks=1` | *(auto)* | `S1` | — | ACK valid! Pull `SCL` low and loop to `S1` for next byte. |
| **`S9`** | Config | `DRV_PIN {SCL=1,SDA=1}, ticks=1` | *(auto)* | `S1` | — | NACK error! Issue `STOP` condition and return to `S1`. |

---

### C. 10BASE-T Ethernet TX (`60 MHz` -> `10 Mbps` Manchester)

*RP2350 streams pre-encoded `{tx_p, tx_n}` half-bit pairs (`50 ns` = 3 cycles @ `60 MHz`).*

| State | Word Type | Action / Config | Guard | `NEXT_T` | `NEXT_F` | What Happens |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`S0`** | Config | `SET_DIV 3` | *(auto)* | `S1` | — | `3` cycles per `50 ns` half-bit step. |
| **`S1`** | Config | `CFG_FRM len=8, DUAL_LANE` | *(auto)* | `S2` | — | 8 half-bit steps per chunk, 2-pin differential (`IDLE=0`). |
| **`S2`** | FSM | `IDLE` | `FIFO_NE` | `S3` | `S2` | Park `{tx_p, tx_n} = {0,0}` until TX FIFO has packet data. |
| **`S3`** | FSM | `XFER_FRM` | `FIFO_NE` | `S3` | `S2` | Stream chunks back-to-back (`S3 -> S3`) with 0-cycle gaps; drop to `S2` on EOP. |

---

### D. CAN TX with Non-Destructive Bitwise Arbitration (`60 MHz` -> `500 kbps`)

*Combines bit-by-bit priority arbitration (`S4`–`S5`) with fast bulk shifting (`S6`–`S7`).*

| State | Word Type | Action / Config | Guard | `NEXT_T` | `NEXT_F` | What Happens |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`S0`** | Config | `SET_DIV 120` | *(auto)* | `S1` | — | `120` cycles per CAN bit (`500 kbps` @ `60 MHz`). |
| **`S1`** | FSM | `IDLE` | `BUS_IDLE` | `S2` | `S1` | Wait for 11 consecutive recessive bits (Interframe Space). |
| **`S2`** | Config | `CFG_FRM len=13, OPEN_DRAIN` | *(auto)* | `S3` | — | Load `FRM_CNT = 13` (SOF + 11-bit ID + RTR), open-drain. |
| **`S3`** | FSM | `IDLE` | `FIFO_NE` | `S4` | `S3` | Wait for RP2350 to push arbitration word into TX FIFO. |
| **`S4`** | FSM | `XFER_BIT` | `BUS_OK` | `S5` | `S1` | Shift 1 ID bit; if `TX=1 & RX=0` (`BUS_OK=0`), abort to `S1`! |
| **`S5`** | FSM | `IDLE` | `CNT_NZ` | `S4` | `S6` | If `FRM_CNT > 0`, arbitrate next bit (`S4`); else won bus (`S6`). |
| **`S6`** | Config | `CFG_FRM len=64, OPEN_DRAIN` | *(auto)* | `S7` | — | Won priority! Configure 64-bit payload + CRC chunk. |
| **`S7`** | FSM | `XFER_FRM` | `ALWAYS` | `S1` | `S1` | Blast remainder of CAN frame at full speed, then go to `S1`. |

---

### E. 10BASE-T Ethernet RX with Clock & Data Recovery (`Core 2` @ `60 MHz`)

#### Hardware CDR Mechanism

In 10BASE-T Manchester encoding, every `100 ns` bit cell (`6` cycles @ `60 MHz`) has a **guaranteed mid-bit transition** (`1->0` = bit `1`, `0->1` = bit `0`):

1. **Edge Detection (`EDGE_DET`):** When the preamble begins, `EDGE_DET` triggers on the first differential transition and starts the internal `6-cycle` bit-timer (`DIV_REG = 6`).
2. **Digital PLL (`EDGE_SYNC` mode):** Whenever `EDGE_SYNC = 1`, any incoming edge near the expected mid-bit point (`tick 3`) snaps the internal phase counter to `tick 3`. That locks the recovered clock to the sender's oscillator and eliminates drift across a 1,500-byte Ethernet frame.
3. **Data Sampling:** The RX shifter samples the raw wire **before** the mid-bit transition (`tick 1`) and **after** (`tick 4`), decoding `10 -> 1` and `01 -> 0` directly into the RX shift register. If no transition occurs for more than `1.5` bit times (`9` cycles), the line is back in `TP_IDL` (End-of-Packet), and `EDGE_DET` evaluates false.

#### Ethernet RX Core State Table

| State | Word Type | Action / Config | Guard | `NEXT_T` | `NEXT_F` | What Happens |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`S0`** | Config | `SET_DIV 6` | *(auto)* | `S1` | — | `6` cycles = `100 ns` full Manchester bit period @ `60 MHz`. |
| **`S1`** | Config | `CFG_FRM len=8, EDGE_SYNC` | *(auto)* | `S2` | — | 8 decoded bits/byte, DPLL edge phase-lock enabled. |
| **`S2`** | FSM | `IDLE` | `EDGE_DET` | `S3` | `S2` | Wait for first preamble edge (`S2 -> S2` while link is idle). |
| **`S3`** | FSM | `XFER_FRM` | `EDGE_DET` | `S3` | `S4` | Recover clock on mid-bit edges, decode & push bytes to RX FIFO (`S3 -> S3`). |
| **`S4`** | FSM | `IDLE` | `ALWAYS` | `S2` | `S2` | `TP_IDL` detected (edges stopped); flush partial byte/status to RX FIFO and return to `S2`. |










Sticking with your 32-state Hardware FSM Sequencer while keeping heavy symbol encoding (like Manchester) on the RP2350 is a very smart engineering boundary. Your core stays clean, deterministic, and cycle-accurate without creeping into bloat.
When you actually implement and stress-test an FSM-based I/O engine like this in an emulator, five subtle hardware details usually turn out to be the missing pieces between "clean ISA on paper" and "zero-bug protocol execution."

1. Shift Direction & Bit-Order Control (MSB vs. LSB First)

Protocols disagree on which bit leaves the wire first:
• UART: Shifts LSB first (bit 0 to bit 7).
• I2C, SPI, CAN, Ethernet: Shift MSB first (bit 7 down to bit 0).
• What to add: One bit in MODE_REG (SHIFT_MSB = 0/1) so the RP2350 doesn't have to bit-reverse every UART byte in software before pushing to the TX FIFO.

2. RX Sampling Offset (SAMPLE_PHASE)

On TX, you drive pins at the start of a DIV_REG bit period (tick 0). On RX, sampling at tick 0 reads right on the noisy transition edge!
• UART: Needs to wait 0.5 * DIV_REG after the start-bit falling edge, then sample at 50% of each bit.
• CAN: Typically samples at 75%–80% of DIV_REG (to let bus propagation and ringing settle).
• What to add: Either a small SAMPLE_PT field (e.g., 50% vs 75% of DIV_REG) or a HALF_TICK option on IDLE/DRV_PIN so RX alignment lands dead-center in the eye diagram.

3. Partial-Frame Flush & Packet Framing (EOF / PUSH_RX)

In fixed-length protocols (UART 8N1, I2C 8-bit), FRM_CNT hits 0 cleanly and pushes a complete byte to the RX FIFO. In variable-length packets (10BASE-T Ethernet or CAN), a packet might end mid-word, or the RP2350 needs to know where one packet stops and the next begins.
• What to add:
	• An explicit FLUSH_RX action (or side-effect on S4 when EDGE_DET goes false) that pushes any partially shifted RX bits into the RX FIFO along with a PACKET_END tag bit (e.g., bit [16] of a 17-bit FIFO entry).
	• Without a packet boundary flag in the RX FIFO, two back-to-back Ethernet frames will merge into one continuous stream of bytes in RP2350 memory.

4. FIFO Underrun / Overrun Behavior

What happens on the exact clock cycle when XFER_FRM finishes bit 7, expects the next byte from TX FIFO, and the RP2350 hasn't pushed it yet?
• TX Underrun: If the TX FIFO runs dry mid-packet (e.g., during 10BASE-T), does the core hold the last pin state (bad for Ethernet), park at IDLE_HIGH/LOW (good—cleanly creates TP_IDL), and set an ERR_UNDERRUN status bit?
• RX Overrun: If the RX FIFO is full when a byte finishes shifting, does the core drop the byte and set ERR_OVERRUN?
• What to add: A tiny Status Register readable by the RP2350 (BUSY, ARB_LOST, NACK_ERR, UNDERRUN, OVERRUN) so the host knows why a frame stopped.

5. Core-to-Core / Host Synchronization (IRQ or EVT_FLAG)

Right now, Core 1 (TX) and Core 2 (RX) run independently. For half-duplex protocols (like I2C read/write turnaround, CAN RX receiving while TX arbitrates, or notifying the RP2350 that a frame finished):
• What to add: A 1-bit NOTIFY_HOST (IRQ) flag on FSM transitions (or an internal CORE_SYNC guard between Core 1 and Core 2). That lets TX tell RX "I just sent the I2C read address—start clocking in the slave's data byte now," or wake the RP2350 immediately when a full packet lands in the RX FIFO.

Quick Checklist Summary


Missing Piece	Where It Lives	Why It Saves You Pain Later
MSB / LSB shift bit	MODE_REG (1 bit)	Native UART (LSB) + I2C/CAN/SPI (MSB) without bit-swapping in C.
RX sample point (50% / 75%)	DIV_REG / MODE_REG	Clean center-bit sampling for UART and propagation-safe sampling for CAN.
RX EOP tag + FLUSH_RX	RX FIFO word (bit 16)	Separates consecutive Ethernet or CAN frames cleanly in the FIFO.
Sticky Error/Status bits	Memory-mapped status reg	Reports NACK, ARB_LOST, and FIFO_UNDERRUN back to the RP2350.
Host IRQ / Core Sync	FSM action flag	Coordinates TX/RX turnaround (I2C reads) and wakes the RP2350 on packet RX.

Adding these five small hooks doesn't change your clean 16-bit FSM instruction format at all—it just hardens the data path around it so edge cases never break your protocols.
Would you like to pack these status flags and FIFO metadata bits into a clean register map for the RP2350 Dual-SPI host interface next?
