```py
import math
import matplotlib.pyplot as plt

SYS_CLK_HZ = 60_000_000
SPI_CLK_HZ = 20_000_000
CLKS_PER_SCK = SYS_CLK_HZ // SPI_CLK_HZ  # 3 sys clocks per SCK
BITS_PER_SCK = 2                         # Dual SPI

def sim_fifo(fifo_bits, t_bit_clks, turnaround_clks=180, burst_words=4, word_bits=16, margin_bits=16, mode="dynamic_ae", sim_clks=200_000):
    burst_bits = burst_words * word_bits
    if mode == "empty":
        ae_thresh = 0
    else:
        ae_thresh = min(
            math.ceil(turnaround_clks / t_bit_clks) + margin_bits,
            max(0, fifo_bits - burst_bits),
        )

    occ = fifo_bits // 2
    bit_timer = starved = ovf_bits = occ_sum = bursts = 0
    state, spi_timer, rem_bits, sck_cnt = "IDLE", 0, 0, 0

    for _ in range(sim_clks):
        if occ > 0:
            bit_timer += 1
            if bit_timer >= t_bit_clks:
                bit_timer = 0
                occ -= 1
        else:
            starved += 1

        if state == "IDLE" and occ <= ae_thresh:
            state, spi_timer = "TURNAROUND", turnaround_clks
        elif state == "TURNAROUND":
            spi_timer -= 1
            if spi_timer <= 0:
                state, rem_bits, sck_cnt = "SHIFTING", burst_bits, 0
        elif state == "SHIFTING":
            sck_cnt += 1
            if sck_cnt >= CLKS_PER_SCK:
                sck_cnt = 0
                rem_bits -= BITS_PER_SCK
                if rem_bits % word_bits == 0:
                    if occ + word_bits <= fifo_bits:
                        occ += word_bits
                    else:
                        ovf_bits += word_bits
                if rem_bits <= 0:
                    state = "IDLE"
                    bursts += 1

        occ_sum += occ

    return {
        "ae": ae_thresh,
        "avg_fill": 100.0 * (occ_sum / sim_clks) / fifo_bits,
        "starve": 100.0 * starved / sim_clks,
        "ovf_bits": ovf_bits,
        "bursts": bursts,
    }

scenarios = [("10BASE-T (T=6)", 6), ("2 Mbps (T=30)", 30), ("I2C 400k (T=150)", 150), ("UART 115k (T=521)", 521)]

for fifo_bits in [128, 256]:
    b_words = 2 if fifo_bits == 128 else 4
    print(f"\n--- FIFO={fifo_bits}b ({fifo_bits//16} words), burst={b_words} words ---")
    empty_s, dyn_s = [], []
    for label, t_bit in scenarios:
        r_e = sim_fifo(fifo_bits, t_bit, burst_words=b_words, mode="empty")
        r_d = sim_fifo(fifo_bits, t_bit, burst_words=b_words, mode="dynamic_ae")
        empty_s.append(r_e["starve"])
        dyn_s.append(r_d["starve"])
        print(f"{label:18s} | EMPTY starve={r_e['starve']:5.2f}% | DYN(AE={r_d['ae']:3d}b) fill={r_d['avg_fill']:5.1f}% starve={r_d['starve']:5.2f}% ovf={r_d['ovf_bits']}b bursts={r_d['bursts']}")

    plt.figure(figsize=(7, 3.5))
    x = range(len(scenarios))
    plt.bar([i - 0.18 for i in x], empty_s, width=0.36, label="Wait for Empty")
    plt.bar([i + 0.18 for i in x], dyn_s, width=0.36, label="Dynamic Almost-Empty")
    plt.xticks(x, [s[0] for s in scenarios])
    plt.ylabel("Starvation (%)")
    plt.title(f"TX FIFO Starvation ({fifo_bits}-bit FIFO, 60 MHz Sys / 20 MHz Dual SPI)")
    plt.legend()
    plt.tight_layout()
    plt.show()
```

Result

```
--- FIFO=128b (8 words), burst=2 words ---
10BASE-T (T=6)     | EMPTY starve=51.42% | DYN(AE= 46b) fill=  9.5% starve=16.10% ovf=0b bursts=872
2 Mbps (T=30)      | EMPTY starve=17.44% | DYN(AE= 22b) fill= 24.5% starve= 0.00% ovf=0b bursts=207
I2C 400k (T=150)   | EMPTY starve= 3.98% | DYN(AE= 18b) fill= 26.1% starve= 0.00% ovf=0b bursts=41
UART 115k (T=521)  | EMPTY starve= 1.02% | DYN(AE= 17b) fill= 26.9% starve= 0.00% ovf=0b bursts=11
```

```
--- FIFO=256b (16 words), burst=4 words ---
10BASE-T (T=6)     | EMPTY starve=34.58% | DYN(AE= 46b) fill= 15.1% starve= 0.00% ovf=0b bursts=519
2 Mbps (T=30)      | EMPTY starve= 9.49% | DYN(AE= 22b) fill= 18.4% starve= 0.00% ovf=0b bursts=103
I2C 400k (T=150)   | EMPTY starve= 1.94% | DYN(AE= 18b) fill= 19.9% starve= 0.00% ovf=0b bursts=20
UART 115k (T=521)  | EMPTY starve= 0.41% | DYN(AE= 17b) fill= 22.2% starve= 0.00% ovf=0b bursts=5
```


Thanks to gemini colab to run this and got the result and bar chart. 
This is a simulation proof that dynamic empty will work at higher speed it will not starve our FIFO

For now just did a sim with size as 128 and 256 bits. Need to explore tradeoff memory area vs dynamic size calculation area and arrive at a sweet spot.

Those are the two main extremes—**logic/timing smarts (dynamic `almost_empty`)** versus **storage cushion (bigger FIFO)**—though you also have a **middle ground** and can even combine a small threshold with a moderate FIFO.

### 1. Dynamic `almost_empty` (Smarter Trigger, Smaller FIFO)

* **What it does:** Keeps the FIFO smaller and adjusts when `almost_empty` fires based on `T_bit` (and known SPI timing), giving the RP2350 more lead time on fast protocols (`10BASE-T`) and less on slow ones (`UART`/`I2C`).
* **Trade-off:** Saves flip-flops and read-mux area, while adding a small comparator/lookup block and needing accurate SPI turnaround assumptions.

### 2. Big FIFO (More Cushion, Simpler Trigger)

* **What it does:** Gives `TX_FIFO` enough capacity to absorb burst latency and slow firmware/SPI jitter without needing smart `T_bit`-aware thresholds.
* **Trade-off:** Saves comparator logic, but costs **standard-cell flip-flops and mux area**—which can get tight on Tiny Tapeout alongside your dual sequencers and instruction memories.

### 3. The Middle Ground (Often Best on Tiny Tapeout)

* You don't have to force a binary choice between "tiny FIFO + complex math" and "huge FIFO."
* A **moderate FIFO** (such as `128` or `256` bits) paired with a **simple 2- or 3-tier `almost_empty` watermark** (e.g., high watermark for fast `T_bit`, low watermark for slow `T_bit`) usually balances flip-flop count, low logic overhead, and zero/low starvation without bloating tile usage.













Let’s walk through **Dynamic `AE` (`almost_empty`)** from first principles—why it exists, how it works in your RP2350 + Tiny Tapeout architecture, and the exact math behind how we calculated it.

---

### 1. Why Do We Need Dynamic `AE`?

Think of your **TX FIFO** as a small water bucket feeding a leaky tap (the serial transmitter):

* **The tap (`TX Core`)** drains `1` bit every `t_bit_clks` system clocks (determined by `SET_DIV` and any prescaler at `60–66 MHz`).
* **Refilling the bucket isn't instant.** Once the FIFO drops low enough to trigger a refill, there is a **refill latency (`total_lag`)**—the time it takes for the refill trigger/notification, RP2350 reaction, and SPI1 transfer startup/shifting to actually land new bits in the FIFO.

If you use a **fixed (static) `AE` threshold** (say, `32` bits):

* **On a fast link (`10BASE-T`, `t_bit_clks = 6`):** During a `324`-clock refill lag, `324 / 6 = 54` bits drain out. A `32`-bit static `AE` triggers way too late—the bucket runs dry (`starvation`) before the new burst arrives.
* **On a slow link (`UART 115k`, `t_bit_clks = 521`):** Almost nothing drains during the lag, while a big burst landing on a nearly full FIFO can clip/overflow (`ovf_bits > 0`).

**Dynamic `AE` adapts the trigger point to the speed of the protocol.** Fast drain rates need an **earlier** trigger (higher `AE` bit count) to beat the refill lag; slow drain rates can use a **later** trigger (lower `AE` bit count) so there is plenty of empty space left for the incoming burst.

---

### 2. How We Do Dynamic `AE` in Your Architecture

Instead of burning Tiny Tapeout logic cells on hardware dividers and clamping logic, **the RP2350 computes `AE` during setup and writes it to a CSR register** on the ASIC (via Dual SPI #1 mode `2'b11`):

1. **RP2350 picks the protocol timing (`t_bit_clks`)** for Core 1 (e.g., `6` clocks/half-bit or bit for `10BASE-T`, `30` for `2 Mbps`, `521` for `115.2k` UART).
2. **RP2350 picks `burst_words**` (`burst_bits = burst_words * 16`) for that speed/protocol profile.
3. **RP2350 calculates `AE**` using the formula below and writes `TX_AE_THRESH` into the ASIC's control register.
4. **ASIC Core 1 / TX FIFO** simply compares current FIFO occupancy against `TX_AE_THRESH`—no heavy math inside the 32-tile ASIC.

---

### 3. How We Calculated `AE` (Step-by-Step Math)

#### Step 1: Total Refill Lag (`total_lag` in system clocks)

Add up the delay from the moment refill is needed until words start landing in the TX FIFO:

$$\text{total\_lag} = \text{notify\_lag} + \text{rp\_react\_clks} + \text{spi1\_start\_clks}$$

*(In your simulation example with `SPI2` notification: `180 + 120 + 24 = 324` clocks.)*

#### Step 2: Bits Drained During Lag (`drained_during_lag`)

Since `1` bit drains every `t_bit_clks` clocks, the worst-case number of bits that leave the FIFO during `total_lag` is:

$$\text{drained\_during\_lag} = \left\lceil \frac{\text{total\_lag}}{t\_bit\_clks} \right\rceil$$

We use **ceiling** ($\lceil \cdot \rceil$) so a fractional bit still counts as a full bit drained.

#### Step 3: Add Safety Margin (`raw_ae`)

Add a small cushion (`margin_bits`, e.g., `16` bits = 1 word) to absorb minor jitter or boundary timing:

$$\text{raw\_ae} = \text{drained\_during\_lag} + \text{margin\_bits}$$

#### Step 4: Clamp Against Burst Size to Prevent Overflow (`AE`)

A burst of `burst_bits` needs at least `burst_bits` of free room in a `fifo_bits` FIFO so words don't overflow the top. The maximum safe occupancy at which a burst can safely start without clipping is `fifo_bits - burst_bits`:

$$\text{AE} = \min\big(\text{raw\_ae},\ \max(0,\ \text{fifo\_bits} - \text{burst\_bits})\big)$$

---

### 4. Concrete Numbers from Your Simulation (`fifo_bits = 256`, `total_lag = 324`, `margin_bits = 16`)

* **Fast (`t_bit_clks = 6`, `burst = 8w = 128b`):**
* `drained_during_lag` = $\lceil 324 / 6 \rceil = 54\text{b}$
* `raw_ae` = $54 + 16 = 70\text{b}$
* `max_safe_ae` = $256 - 128 = 128\text{b}$
* **Final `AE**` = $\min(70, 128) = \mathbf{70\text{b}}$ (triggers early so `10BASE-T` doesn't starve).


* **Slow (`t_bit_clks = 521`, `burst = 4w = 64b`):**
* `drained_during_lag` = $\lceil 324 / 521 \rceil = 1\text{b}$
* `raw_ae` = $1 + 16 = 17\text{b}$
* `max_safe_ae` = $256 - 64 = 192\text{b}$
* **Final `AE**` = $\min(17, 192) = \mathbf{17\text{b}}$ (triggers late, leaving plenty of room so a `64b` burst won't overflow).
