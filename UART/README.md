# UART

This Verilog UART sends and receives 8-bit frames with one start bit, optional even or odd parity, and one stop bit. Data is sent least significant bit first.

## Full-Duplex UART Top Level

[UART_TOP](TOP/TOP.v) connects the transmitter and receiver so they can run simultaneously on separate serial lines. Both share an active-low reset and parity settings.

- Supply `TX_CLK` at the baud rate and `RX_CLK` at `PRESCALE × baud rate`. The design expects these clocks as inputs.
- Pulse `TX_DATA_VALID` for one transmit clock with `TX_DATA` ready and `TX_BUSY` low.
- Read `RX_DATA` when `RX_DATA_VALID` pulses.
- Keep prescale and parity settings stable while frames are in progress. Set `PARITY_EN` to enable parity and `PARITY_TYPE` to `0` for even or `1` for odd.

## Transmitter Top Level

[TOP_Tx](Tx/TOP_UART_Tx.v) sends one bit per clock. See the [transmitter README](Tx/README.md) for its interface and standalone tests.

## Receiver Top Level

[TOP_Rx](Rx/TOP_Rx.v) synchronizes the serial input and checks the start, parity, and stop bits. It supports 4×, 8×, 16×, and 32× oversampling. Unsupported prescales leave the receiver idle.

### Receiver Edge and Bit Counter

The [counter](Rx/Edge_Counter.v) tracks receive clocks per bit and signals when the eighth data bit completes.

## Run the simulations

From `UART/Rx`, create the ModelSim `work` library if needed, then compile and run the two integration testbenches.

```text
vlib work
vlog -work work ../TOP/TOP.v ../TOP/TOP_tb.v ../Tx/TOP_UART_Tx.v ../Tx/FSM_Tx.v ../Tx/Serializer.v ../Tx/ParityCalc.v ../Tx/Mux_Tx.v TOP_Rx.v TOP_Rx_tb.v FSM_Rx.v Edge_Counter.v Data_Sample.v Deserializer.v Start_Check.v Stop_check.v Parity_Check.v
vsim -c work.TOP_Rx_tb -do "run -all; quit -f"
vsim -c work.UART_TOP_tb -do "run -all; quit -f"
```

The receiver bench passes 40 tests, including back-to-back frames, baud offsets, and invalid frames. The full-duplex bench passes seven tests at 8× oversampling.
