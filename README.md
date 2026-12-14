# NEC Infrared Remote Protocol in eSim

A circuit-level model of the NEC infrared remote-control protocol. The transmitter and the receiver are written in Verilog and simulated in eSim (Icarus Verilog co-simulation with Ngspice).

- eSim project page: https://esim.fossee.in/circuit-simulation-project/esim-circuit-simulation-run/941
- Listed as completed project #426 on the eSim Circuit Simulation Project page (esim.fossee.in)

<img width="1655" height="861" alt="01_schematic" src="https://github.com/user-attachments/assets/863a1f96-8fda-4534-99e1-b464e4311707" />


## Problem statement

Design, model and verify a communication protocol at the circuit level using only eSim.

The goals were to:
1. choose a communication protocol,
2. model the transmitter and the receiver,
3. connect them and simulate the system,
4. verify the data transfer from the transmitter to the receiver,
5. check the timing, the synchronization and the error handling.

The protocol chosen here is the NEC infrared remote-control protocol, modelled with Verilog transmitter and receiver blocks in eSim.

## Frame timing

One time unit is T = 562.5 µs in the real protocol.

| Part | Length | Real NEC | This simulation |
|---|---|---|---|
| Leader burst | 16 T | 9 ms | 5.12 µs |
| Leader gap | 8 T | 4.5 ms | 2.56 µs |
| Bit 0 | 1 T burst + 1 T gap | 1.125 ms | 0.64 µs |
| Bit 1 | 1 T burst + 3 T gap | 2.25 ms | 1.28 µs |
| Stop burst | 1 T | 562.5 µs | 0.32 µs |

Every frame here has 16 ones and 16 zeros (because of the inverted bytes), so a frame lasts 121 T.

### Time scaling

The timing is scaled down to keep the simulation short:
- One time unit T is 32 cycles of a 100 MHz clock, which is 320 ns instead of 562.5 µs. A frame lasts 121 T = 38.72 µs.
- The carrier is the clock divided by two, so it is **50 MHz in the simulation, not the real 38 kHz**. This gives 16 carrier cycles per time unit (about 21 in a real NEC signal). The protocol logic is the same.

## Modules

**`nec_tx`** (parameters: `T_CLKS = 32`, `CARR_HALF = 1`)

| Port | Direction | Description |
|---|---|---|
| `clk`, `rst` | in | clock, active-high synchronous reset |
| `start` | in | one-clock pulse to send a frame |
| `addr[7:0]`, `cmd[7:0]` | in | address and command to send |
| `inj_en`, `inj_idx[4:0]` | in | test only: flip bit `inj_idx` of the frame |
| `ir_out` | out | carrier-gated output |
| `burst` | out | burst envelope |
| `busy` | out | high while a frame is being sent |

**`nec_rx`** (parameters: `T_CLKS = 32`, `CARR_TO = 4`)

| Port | Direction | Description |
|---|---|---|
| `clk`, `rst` | in | clock, active-high synchronous reset |
| `ir_in` | in | input from the transmitter |
| `addr_out[7:0]`, `cmd_out[7:0]` | out | last good address and command |
| `valid` | out | pulse: good frame |
| `err` | out | pulse: bad frame (check failed or timing error) |

## Results

**Verilog testbench** (`verilog/tb_nec.v`): five address and command pairs received correctly, four single-bit errors detected, `ALL TESTS PASSED`.

<img width="1920" height="983" alt="02_testbench" src="https://github.com/user-attachments/assets/54c9af87-97fa-43a5-8674-37ef62cf5e47" />


**eSim / Ngspice run (100 µs, two frames):**
- Frame 1 (address `0x59`, command `0x16`) starts at about 1 µs. `valid` pulses at about 40 µs, and the received address and command are `0x59` and `0x16`.
- Frame 2 starts at about 51 µs with bit 3 flipped. `valid` stays low and `err` pulses at about 90 µs. The received data does not change.

<img width="1920" height="1080" alt="03_waveform" src="https://github.com/user-attachments/assets/196bceab-3218-491f-9cff-056bc8f68039" />

### More plots

Received address and command bits (all settle after the first frame):

<img width="1920" height="1080" alt="04_addr_a0_a5" src="https://github.com/user-attachments/assets/c67fc14f-2fbb-4e2f-a8c6-cf94da345de0" />

<img width="1920" height="1080" alt="05_addr_a6_c3" src="https://github.com/user-attachments/assets/9491a725-a01d-4310-ab79-be297e6394c0" />

<img width="1920" height="1080" alt="06_cmd_c2_c7" src="https://github.com/user-attachments/assets/dad4e4a5-4010-448b-9f5b-790ecd2e9971" />


## Simulation setup in eSim

| Source | Role | Settings |
|---|---|---|
| v1 | clock | pulse 0 to 5 V, 10 ns period (100 MHz) |
| v2 | reset | high for the first 100 ns |
| v3 | start | pulses at 1.005 µs and every 50 µs |
| v4 | inj_en | goes high at 45 µs (so frame 2 has a flipped bit) |
| v5 | logic 1 | DC 5 V |

The address (`0x59`) and command (`0x16`) inputs are tied to the 5 V source (logic 1) or ground (logic 0). `inj_idx` is set to 3. The Ngspice transient analysis runs from 0 to 100 µs with a 1 ns step.

## Repository contents

- `verilog/`: `nec_tx.v`, `nec_rx.v`, `tb_nec.v` (testbench)
- `esim_project/`: the eSim project (`NEC_IR.kicad_sch`, `NEC_IR.cir`, `NEC_IR.cir.out`, `NEC_IR.proj`)
- `images/`: schematic and result screenshots
- `docs/`: the abstract submitted to the eSim Circuit Simulation Project (`NEC_IR_Abstract.pdf`)

## How to run

Tested with eSim 2.6 (KiCad 9, Ngspice, Icarus Verilog).

**Testbench only**
1. Open eSim and click the Makerchip (Verilog) tile, then the **Author** tab.
2. Add `nec_tx.v` and `nec_rx.v`, then open the **Verify** tab.
3. Paste `tb_nec.v` into the testbench tab and click **Simulate**.

**Full schematic simulation**
1. In the Verilog **Convert** tab, build `nec_tx` and then `nec_rx` with **Dual Co-sim**. This creates the schematic symbols in the `eSim_NgVeriCosim` library.
2. Open the project in `esim_project/` and click **Simulate**.
3. In the plot window, select the signals starting with `p_`, such as `p_valid`, `p_err`, `p_busy`, `p_ir`, `p_a7` to `p_a0` and `p_c7` to `p_c0`.

The `p_` signals come from the `dac_bridge` lines in `NEC_IR.cir.out`, which convert the digital signals to analog levels for plotting. **Do not click Convert to Ngspice**, because it regenerates the netlist and removes those lines.

## Limitations

- The simulation is digital only. There is no analog channel between the transmitter and the receiver.
- The error is injected inside the transmitter, not on a channel.
- The carrier is 50 MHz instead of 38 kHz, because of the time scaling described above.

## License

As stated in the copyright transfer for the eSim Circuit Simulation Project, FOSSEE releases the circuit simulation under the Creative Commons Attribution-ShareAlike 4.0 International License (https://creativecommons.org/licenses/by-sa/4.0/).

## References

- NEC infrared protocol description: https://www.sbprojects.net/knowledge/ir/nec.php
- NEC infrared protocol timing: https://techdocs.altium.com/display/FPGA/NEC+Infrared+Transmission+Protocol
- eSim, FOSSEE Project, IIT Bombay: https://esim.fossee.in
