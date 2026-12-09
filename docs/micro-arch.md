
## Diagram

```mermaid 
---
config:
  flowchart:
    curve: linear
  theme: default
---
flowchart TB
    RP["RP2350"]

    subgraph EMU["Emulator"]
        direction LR
        DSPI1["Dual SPI #1"]
        DSPI2["Dual SPI #2"]
    end

    RP --SCK--> DSPI1
    RP --CS--> DSPI1
    RP --IO0--> DSPI1
    RP --IO1--> DSPI1

    DSPI2 --SCK--> RP
    DSPI2 --CS--> RP
    DSPI2 --IO0--> RP
    DSPI2 --IO1--> RP
```

## Dual SPI target #1 

## Dual SPI host #2

## target_SPI_decoder


## Tx instruction memory

## Rx instruction memory

## Tx FIFO

* Its an synchronous FIFO, since our bit shifter is working on system clock only. 
* This Tx FIFO is directly connected


### 3. UART TX State Transition Table (5 States)

| State (`curr_st`) | Role | `out[5:0]` (`stop_sh, start_sh, stop_bd, start_bd, mux[1:0]`) | `in_mask` (`[5:0]`) | `expected_in` (`[5:0]`) | Condition Checked | `pos_next_st` (True) | `neg_next_st` (False) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **`0` (`IDLE`)** | Output `1`. Counters/shifter stopped (`is_running=0`), auto-preloading `din`. | `6'b00_00_01` (`mux=01` -> `1`) | `6'b000_001` | `6'b000_001` | `tx_start == 1` | **`1` (`START_INIT`)** | **`0` (`IDLE`)** |
| **`1` (`START_BIT`)** | Output `0`. Start `bit_time_gen` and hold `0` until first `bit_tick`. | `6'b00_01_00` (`start_bd=1`, `mux=00` -> `0`) | `6'b000_010` | `6'b000_010` | `bit_tick == 1` | **`2` (`DATA_BITS`)** | **`1` (`START_BIT`)** |
| **`2` (`DATA_BITS`)** | Output `shifter_dout`. Start `shifter` & `bit_counter`; shift on each `bit_tick`. | `6'b01_00_10` (`start_sh=1`, `mux=10` -> `dout`) | `6'b000_100` | `6'b000_100` | `bit_cnt_done == 1` | **`3` (`STOP_BIT`)** | **`2` (`DATA_BITS`)** |
| **`3` (`STOP_BIT`)** | Stop `shifter` & `bit_counter`; immediately drive `1` for one `bit_tick`. | `6'b10_00_01` (`stop_sh=1`, `mux=01` -> `1`) | `6'b000_010` | `6'b000_010` | `bit_tick == 1` | **`4` (`CLEANUP`)** | **`3` (`STOP_BIT`)** |
| **`4` (`CLEANUP`)** | Stop `bit_time_gen` (`stop_bd=1`) so it reloads for next frame; return to `IDLE`. | `6'b00_10_01` (`stop_bd=1`, `mux=01` -> `1`) | `6'b000_000` | `6'b000_000` | Always true (`mask=0`) | **`0` (`IDLE`)** | **`0` (`IDLE`)** |