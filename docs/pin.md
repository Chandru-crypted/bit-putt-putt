# Pin

To lock down your pin budget before writing more RTL, you have **24 user-configurable pins** split into three banks:

* **`ui_in[7:0]`** — 8 inputs into your ASIC
* **`uo_out[7:0]`** — 8 outputs from your ASIC
* **`uio[7:0]`** — 8 bidirectional pins (`uio_oe[i] = 1` drives `uo`/output, `uio_oe[i] = 0` reads `uio_in` as input)

Because your chip is **reconfigurable** across **UART, I2C, SPI, and 10 Mbps Ethernet**, you don't need separate pins active all at once for every protocol—you can give **TX/RX host links** and **10 Mbps Ethernet** clean slots, and let **bidirectional/shared lines (`uio` / `ui_in` / `uo_out`)** serve UART, I2C, or SPI depending on the loaded configuration.

---

### Proposed 24-Pin Allocation

#### 1. Dedicated Inputs: `ui_in[7:0]` (8 pins)

| Pin | Signal | Role & Notes |
| --- | --- | --- |
| `ui_in[0]` | `host_sck` | Clock from RP2350 for loading instructions & pushing TX data |
| `ui_in[1]` | `host_cs_n` | Active-low frame/select from RP2350 (or packet frame strobe) |
| `ui_in[2]` | `host_d0` | Host-to-ASIC serial/dual data lane 0 (from RP2350) |
| `ui_in[3]` | `host_d1` | Host-to-ASIC dual data lane 1 (from RP2350, for 2-bit/cycle writes) |
| `ui_in[4]` | `eth_rx_in` | Clean 0V/3.3V digital output from external Ethernet RX comparator |
| `ui_in[5]` | `uart_rx_in` | UART RX input (or shared/muxed serial RX input) |
| `ui_in[6]` | `spi_miso_in` | SPI MISO input when acting as SPI controller |
| `ui_in[7]` | `host_rx_rdy` | Optional backpressure input from RP2350 (`1` = RP2350 ready to accept RX push) |

#### 2. Dedicated Outputs: `uo_out[7:0]` (8 pins)

| Pin | Signal | Role & Notes |
| --- | --- | --- |
| `uo_out[0]` | `push_sck` | Emulator-driven push clock to RP2350 for RX FIFO data |
| `uo_out[1]` | `push_d0` | Emulator-to-RP2350 RX push data lane 0 |
| `uo_out[2]` | `push_d1` | Emulator-to-RP2350 RX push data lane 1 (2 bits/push clock) |
| `uo_out[3]` | `push_valid` | Asserted while clocking valid RX FIFO bits/words to RP2350 |
| `uo_out[4]` | `eth_tx_p` | 10BASE-T positive drive pin (to external resistor network + MagJack) |
| `uo_out[5]` | `eth_tx_n` | 10BASE-T negative drive pin (to external resistor network + MagJack) |
| `uo_out[6]` | `uart_tx_out` | UART TX output (idle high) |
| `uo_out[7]` | `spi_sck_out` | SPI clock output when acting as SPI controller |

#### 3. Bidirectional IOs: `uio[7:0]` (8 pins)

| Pin | Signal | Role & `uio_oe` Discipline |
| --- | --- | --- |
| `uio[0]` | `i2c_sda` | **Open-drain:** drive `0` (`uio_oe=1, uio_out=0`), release to `1` (`uio_oe=0`) via external pull-up |
| `uio[1]` | `i2c_scl` | **Open-drain:** drive `0` (`uio_oe=1, uio_out=0`), release to `1` (`uio_oe=0`) with clock-stretch readback via `uio_in[1]` |
| `uio[2]` | `spi_mosi` | `uio_oe=1` for SPI controller TX; `uio_oe=0` if acting as SPI peripheral MOSI input |
| `uio[3]` | `spi_cs_n` | `uio_oe=1` for SPI controller chip select; `uio_oe=0` if acting as SPI peripheral `CS_n` input |
| `uio[4]` | `aux_io_0` | Spare configurable IO (e.g., extra SPI/UART/handshake or debug/status) |
| `uio[5]` | `aux_io_1` | Spare configurable IO |
| `uio[6]` | `aux_io_2` | Spare configurable IO |
| `uio[7]` | `aux_io_3` | Spare configurable IO |

---

### Why This Layout Works (and What to Watch)

1. **Both host directions have clean paths:**
* **RP2350 $\rightarrow$ Emulator (`ui_in[3:0]`):** Loads instructions and pushes TX data without competing with RX push traffic.
* **Emulator $\rightarrow$ RP2350 (`uo_out[3:0]` + `ui_in[7]`):** Clocks RX FIFO data out when available, with a `push_valid` line and optional `host_rx_rdy` backpressure so you don't overrun the RP2350.


2. **I2C open-drain is respected:** `uio[0]` (`SDA`) and `uio[1]` (`SCL`) only pull low (`oe=1, out=0`) or release (`oe=0`), never actively driving high on a shared bus.
3. **Ethernet TX & RX stay isolated:** `eth_tx_p`/`eth_tx_n` are dedicated outputs (`uo_out[4:5]`), and `eth_rx_in` is a dedicated input (`ui_in[4]`).
4. **Watch `push_sck` speed:** Keep `push_sck` divided down from your `60 MHz` system clock (for example, `10–15 MHz`) so pad delays and RP2350 PIO sampling have plenty of timing margin.

---

### How to Verify Your Pin Map Right Now

1. **Check for duplicate assignments:** Confirm every signal name appears on **at most one** pin index across `ui_in[7:0]`, `uo_out[7:0]`, and `uio[7:0]`. *(Verification: Zero overlapping pin numbers in your table.)*
2. **Check directionality on every protocol:** Verify that inputs (`eth_rx_in`, `uart_rx_in`, `host_sck`) only read `ui_in`/`uio_in`, and outputs (`eth_tx_p/n`, `push_*`) only drive `uo_out`/`uio_out` when `uio_oe` enables them. *(Verification: No pin is driven by two sources at once in RTL or on the board.)*
3. **Check `uio` reset defaults:** Ensure all `uio_oe` bits default to safe states (`0` = input for open-drain I2C/bus lines) on `rst_n` low. *(Verification: Reset testbench shows `uio_oe == 8'h00` immediately after reset.)*