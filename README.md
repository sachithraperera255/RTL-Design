# RTL Design

Verilog RTL design examples covering digital logic, counters, ALU design, register-based storage, and finite-state machines.

## Included Designs

- Basic digital circuit implementations.
- Combinational and sequential logic modules.
- 4-bit counter design with testbench.
- 5-bit up/down counter design with testbench.
- 16-bit ALU design with testbench.
- Modular 16-bit ALU with arithmetic, logic, comparison, shift, and decoder units.
- 8-entry, 16-bit register module with read/write enable controls.
- Mealy finite-state machine digital lock that recognizes the `01011` input sequence, with a testbench.
- Mealy finite-state machine garage door controller with open and closed limit switches.
- Programmable integer clock divider with an enable and active-low reset.
- Fixed 8-bit UART transmitter with a `TOP_Tx` top level connecting the serializer, parity calculator, transmit FSM, and output multiplexer. The integrated RTL and top-level testbench compile with zero errors and warnings. All 36 top-level checks pass across three complete frames (parity disabled, odd parity, and even parity) and a no-request idle test. The top-level testbench and all four component testbenches have saved waveform and transcript PNGs; the top-level transcript includes the 36-check pass summary. Baud timing and additional corner-case coverage remain in progress. See [UART status](UART/README.md).
- UART receiver timing, sampling, deserialization, and frame-checking blocks: an edge/bit counter with 28 passing checks and a data sampler with midpoint sampling at prescale 4 and three-sample majority voting at prescales 8, 16, and 32. The sampler has a dedicated testbench with 177 passing checks across all four supported prescales, reset, and disabled output retention, with saved waveform and result images. The 8-bit deserializer assembles sampled data bits LSB-first, with an asynchronous active-low reset and enable-controlled shifting; its dedicated testbench passes 45 checks across five bytes, including intermediate shifts and disabled output retention, with saved waveform and transcript images. The stop-bit checker registers an error for a low sampled stop bit and retains its result while disabled; its dedicated testbench passes two checks for valid and invalid stop bits, with reset, disabled retention, and error-clearing coverage still pending. The start-bit checker registers an error for a high sampled start bit, clears its result on an asynchronous active-low reset, and retains its result while disabled; its dedicated testbench passes two checks for valid and invalid start bits, with saved waveform and transcript images. A disabled scenario is exercised without a retention assertion; reset, disabled retention, and error-clearing checks remain pending. The receiver parity checker compares the sampled parity bit against the reduction XOR of the received byte, supports even and odd parity, and retains its registered error while disabled. Its self-checking testbench passes eight checks covering matching and mismatched even and odd parity, disabled error retention, and clearing an error with a valid parity bit, with saved waveform and transcript images. Reset is exercised without a dedicated assertion; additional reset and retention coverage and an explicit testbench timescale remain pending. The receiver FSM now includes start, data, optional parity, and stop control, with falling-edge start detection and early stop validation for back-to-back frames. Its dedicated ModelSim testbench passes 249 checks across prescales 4, 8, 16, and 32, including valid frames and start, parity, and stop error cases. The integrated `TOP_Rx` passes 40 ModelSim frame tests across prescales 4, 8, 16, and 32, covering back-to-back frames, baud offsets, frame error rejection, and recovery after an unsupported prescale. The serial input uses a two-flop synchronizer. See [UART receiver progress](UART/README.md#receiver-top-level).
- Full-duplex UART with separate transmit and receive clocks and shared parity settings. The integrated testbench passes seven simultaneous transmit and receive scenarios at receiver prescale 8. See the [UART top-level documentation](UART/README.md#full-duplex-uart-top-level).

## Repository Contents

The repository tracks Verilog source files, testbenches, and supporting design documents. Saved waveform and test transcript PNGs are included in the documentation. Simulator working directories, raw waveform files, raw transcripts, backup files, and local project metadata are ignored.
