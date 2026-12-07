
module UART_TOP
    (
        input wire          TX_CLK,
        input wire          RX_CLK,
        input wire          RST,

        input wire          PARITY_EN,
        input wire          PARITY_TYPE,
        input wire [5:0]    PRESCALE,

        // Transmitter inputs
        input wire [7:0]    TX_DATA,
        input wire          TX_DATA_VALID,

        // Receiver serial input
        input wire          RX_IN,

        // Transmitter outputs
        output wire         TX_OUT,
        output wire         TX_BUSY,

        // Receiver outputs
        output wire [7:0]   RX_DATA,
        output wire         RX_DATA_VALID
    );


    // UART Transmitter
    TOP_Tx TX_inst
    (
        .INPUT_DATA      (TX_DATA),
        .PARITY_ENABLE   (PARITY_EN),
        .DATA_VALID      (TX_DATA_VALID),
        .PARITY_TYPE     (PARITY_TYPE),
        .CLK             (TX_CLK),
        .RST             (RST),

        .BUSY            (TX_BUSY),
        .TX_OUT          (TX_OUT)
    );


    // UART Receiver
    TOP_Rx RX_inst
    (
        .RX_IN           (RX_IN),
        .PARITY_EN       (PARITY_EN),
        .PARITY_TYPE     (PARITY_TYPE),
        .PRESCALE        (PRESCALE),
        .CLK             (RX_CLK),
        .RST             (RST),

        .DATA_VALID      (RX_DATA_VALID),
        .RX_OUT          (RX_DATA)
    );

endmodule
