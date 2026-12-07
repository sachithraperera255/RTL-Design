`timescale 1ns/1ps

module UART_TOP_tb ();

    // One TX clock per UART bit, and eight RX clocks per UART bit.
    // RX_CLK period = 5 ns; TX_CLK period = 40 ns (8x oversampling).
    // This assumes TOP_Tx advances one serial bit on each TX clock.
    localparam integer RX_PRESCALE = 8;
    localparam integer TX_BIT_NS   = 40;

    reg         TX_CLK_TB;
    reg         RX_CLK_TB;
    reg         RST_TB;
    reg         PARITY_EN_TB;
    reg         PARITY_TYPE_TB;
    reg [5:0]   PRESCALE_TB;

    reg [7:0]   TX_DATA_TB;
    reg         TX_DATA_VALID_TB;
    reg         RX_IN_TB;

    wire        TX_OUT_TB;
    wire        TX_BUSY_TB;
    wire [7:0]  RX_DATA_TB;
    wire        RX_DATA_VALID_TB;

    integer     rx_valid_count;
    integer     test_count;
    reg [7:0]   last_received_byte;
    reg         rx_sending;
    reg         saw_overlap;

    // Independent clocks: TX at baud rate, RX at 8x that rate.
    always #20  TX_CLK_TB = ~TX_CLK_TB;
    always #2.5 RX_CLK_TB = ~RX_CLK_TB;

    UART_TOP DUT
    (
        .TX_CLK         (TX_CLK_TB),
        .RX_CLK         (RX_CLK_TB),
        .RST            (RST_TB),
        .PARITY_EN      (PARITY_EN_TB),
        .PARITY_TYPE    (PARITY_TYPE_TB),
        .PRESCALE       (PRESCALE_TB),
        .TX_DATA        (TX_DATA_TB),
        .TX_DATA_VALID  (TX_DATA_VALID_TB),
        .RX_IN          (RX_IN_TB),
        .TX_OUT         (TX_OUT_TB),
        .TX_BUSY        (TX_BUSY_TB),
        .RX_DATA        (RX_DATA_TB),
        .RX_DATA_VALID  (RX_DATA_VALID_TB)
    );

    // RX output monitor: don't miss a one-RX-clock DATA_VALID pulse.
    always @(posedge RX_CLK_TB)
    begin
        #1;
        if(!RST_TB)
        begin
            rx_valid_count   = 0;
            last_received_byte = 8'h00;
        end
        else
        begin
            if(RX_DATA_VALID_TB === 1'b1)
            begin
                rx_valid_count     = rx_valid_count + 1;
                last_received_byte = RX_DATA_TB;
            end
            if(rx_sending && TX_BUSY_TB)
                saw_overlap = 1'b1;
        end
    end

    task initialize;
    begin
        TX_CLK_TB        = 1'b0;
        RX_CLK_TB        = 1'b0;
        RST_TB           = 1'b1;
        PARITY_EN_TB     = 1'b0;
        PARITY_TYPE_TB   = 1'b0;
        PRESCALE_TB      = 6'd8;
        TX_DATA_TB       = 8'h00;
        TX_DATA_VALID_TB = 1'b0;
        RX_IN_TB         = 1'b1;   // UART idle line is HIGH
        rx_valid_count   = 0;
        last_received_byte = 8'h00;
        rx_sending       = 1'b0;
        saw_overlap      = 1'b0;
        test_count       = 0;
    end
    endtask

    task reset;
    begin
        @(negedge RX_CLK_TB);
        RST_TB           = 1'b0;   // Active-LOW reset
        RX_IN_TB         = 1'b1;
        TX_DATA_VALID_TB = 1'b0;
        repeat(3) @(negedge RX_CLK_TB);
        RST_TB = 1'b1;
        repeat(2) @(negedge TX_CLK_TB);
    end
    endtask

    // Transmit one serial bit into the RX input.
    // Adjacent calls change RX_IN exactly PRESCALE clocks apart.
    task send_rx_bit;
        input bit_value;
    begin
        @(negedge RX_CLK_TB);
        RX_IN_TB = bit_value;
        repeat(RX_PRESCALE - 1) @(negedge RX_CLK_TB);
    end
    endtask

    // Simulate a different remote UART device sending to our receiver.
    task send_rx_frame;
        input [7:0] data;
        input       bad_parity;
        input       bad_stop;
        integer i;
        reg parity_bit;
    begin
        rx_sending = 1'b1;
        send_rx_bit(1'b0);        // START
        for(i = 0; i < 8; i = i + 1)
            send_rx_bit(data[i]); // DATA, LSB first

        if(PARITY_EN_TB)
        begin
            parity_bit = (^data) ^ PARITY_TYPE_TB;
            if(bad_parity)
                parity_bit = ~parity_bit;
            send_rx_bit(parity_bit);
        end

        send_rx_bit(bad_stop ? 1'b0 : 1'b1); // STOP

        // Finish the last serial bit period and return to idle.
        @(negedge RX_CLK_TB);
        RX_IN_TB = 1'b1;
        rx_sending = 1'b0;
    end
    endtask

    // Request one transmit frame from TOP_Tx.
    task request_tx;
        input [7:0] data;
    begin
        @(negedge TX_CLK_TB);
        TX_DATA_TB       = data;
        TX_DATA_VALID_TB = 1'b1;
        @(negedge TX_CLK_TB);
        TX_DATA_VALID_TB = 1'b0;
    end
    endtask

    // Independently decode/check TX_OUT at the middle of each bit.
    // The TX start-bit falling edge is our timing reference.
    task check_tx_serial;
        input [7:0] expected_data;
        integer i;
        reg expected_parity;
    begin
        @(negedge TX_OUT_TB);
        #(TX_BIT_NS / 2);
        if(TX_OUT_TB !== 1'b0)
            $fatal(1, "TX START bit incorrect");

        for(i = 0; i < 8; i = i + 1)
        begin
            #TX_BIT_NS;
            if(TX_OUT_TB !== expected_data[i])
                $fatal(1, "TX D%0d: expected %b, got %b",
                          i, expected_data[i], TX_OUT_TB);
        end

        if(PARITY_EN_TB)
        begin
            expected_parity = (^expected_data) ^ PARITY_TYPE_TB;
            #TX_BIT_NS;
            if(TX_OUT_TB !== expected_parity)
                $fatal(1, "TX parity incorrect: expected %b, got %b",
                          expected_parity, TX_OUT_TB);
        end

        #TX_BIT_NS;
        if(TX_OUT_TB !== 1'b1)
            $fatal(1, "TX STOP bit incorrect");
    end
    endtask

    // Full-duplex test: TX sends tx_data while RX receives rx_data.
    task check_full_duplex;
        input [7:0] tx_data;
        input [7:0] rx_data;
        input       enable_parity;
        input       parity_type;
        input       bad_rx_parity;
        input       bad_rx_stop;

        integer count_before;
        reg [7:0] previous_rx_data;
        reg expect_rx_valid;
    begin
        @(negedge TX_CLK_TB);
        if(TX_BUSY_TB !== 1'b0)
            $fatal(1, "TX not idle at start of test");

        PARITY_EN_TB   = enable_parity;
        PARITY_TYPE_TB = parity_type;
        PRESCALE_TB    = 6'd8;

        count_before     = rx_valid_count;
        previous_rx_data = RX_DATA_TB;
        expect_rx_valid  = !bad_rx_stop &&
                           (!enable_parity || !bad_rx_parity);
        saw_overlap      = 1'b0;
        test_count       = test_count + 1;

        // Three concurrent activities: request TX, drive external RX,
        // and independently verify the serial TX waveform.
        fork
            request_tx(tx_data);
            send_rx_frame(rx_data, bad_rx_parity, bad_rx_stop);
            check_tx_serial(tx_data);
        join

        // Allow the registered receiver valid pulse to appear.
        repeat(5) @(negedge RX_CLK_TB);

        if(!saw_overlap)
            $fatal(1, "TC%0d: TX and RX were not active together", test_count);

        if(expect_rx_valid)
        begin
            if(rx_valid_count !== (count_before + 1) ||
               RX_DATA_TB !== rx_data)
                $fatal(1,
                    "TC%0d RX FAIL: expected=%h got=%h valid_pulses=%0d",
                    test_count, rx_data, RX_DATA_TB,
                    rx_valid_count - count_before);
        end
        else
        begin
            if(rx_valid_count !== count_before ||
               RX_DATA_TB !== previous_rx_data)
                $fatal(1,
                    "TC%0d RX FAIL: rejected frame changed output/pulsed valid",
                    test_count);
        end

        $display("PASS TC%0d TX=%h RX=%h PAR_EN=%b PAR_TYP=%b BAD_PAR=%b BAD_STOP=%b",
                 test_count, tx_data, rx_data, enable_parity,
                 parity_type, bad_rx_parity, bad_rx_stop);

        // Idle gap so the next frame starts from a known idle condition.
        repeat(3) @(negedge TX_CLK_TB);
    end
    endtask

    initial
    begin
        $dumpfile("UART_TOP_tb.vcd");
        $dumpvars(0, UART_TOP_tb);

        initialize();
        reset();

        // Different TX and RX bytes prove independent full-duplex paths.
        check_full_duplex(8'hA5, 8'h3C, 1'b0, 1'b0, 1'b0, 1'b0);
        check_full_duplex(8'h55, 8'hA5, 1'b0, 1'b0, 1'b0, 1'b0);

        // Correct even and odd parity on both paths.
        check_full_duplex(8'h07, 8'hA5, 1'b1, 1'b0, 1'b0, 1'b0);
        check_full_duplex(8'h3C, 8'h07, 1'b1, 1'b1, 1'b0, 1'b0);

        // TX remains valid while RX receives deliberately invalid frames.
        check_full_duplex(8'h5A, 8'hC3, 1'b1, 1'b0, 1'b1, 1'b0);
        check_full_duplex(8'h0F, 8'h33, 1'b0, 1'b0, 1'b0, 1'b1);

        // Recovery: both directions work after rejected RX frames.
        check_full_duplex(8'hF0, 8'h96, 1'b0, 1'b0, 1'b0, 1'b0);

        $display("PASS: %0d UART full-duplex tests completed", test_count);
        $finish;
    end

    // Watchdog: stop if a task waits indefinitely for an expected signal.
    initial
    begin
        #20000;
        $fatal(1, "TIMEOUT: full-duplex simulation did not complete");
    end

endmodule
