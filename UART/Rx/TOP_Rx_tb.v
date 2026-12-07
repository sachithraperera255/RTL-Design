
`timescale 1ns/1ps

module TOP_Rx_tb ();

    reg         RX_IN_TB;
    reg         PARITY_EN_TB;
    reg         PARITY_TYPE_TB;
    reg [5:0]   PRESCALE_TB;
    reg         CLK_TB;
    reg         RST_TB;

    wire        DATA_VALID_TB;
    wire [7:0]  RX_OUT_TB;

    integer valid_count;
    integer test_count;
    reg [15:0] last_two_bytes;


    // Count each DATA_VALID pulse
    always @(posedge CLK_TB)
    begin
        #1;

        if(!RST_TB)
        begin
            valid_count = 0;
            last_two_bytes = 16'd0;
        end
        else if(DATA_VALID_TB === 1'b1)
        begin
            valid_count = valid_count + 1;
            last_two_bytes = {last_two_bytes[7:0], RX_OUT_TB};
        end
    end


    // Initialize signals
    task initialize;
    begin
        RX_IN_TB       = 1'b1;
        PARITY_EN_TB   = 1'b0;
        PARITY_TYPE_TB = 1'b0;
        PRESCALE_TB    = 6'd8;
        CLK_TB         = 1'b0;
        RST_TB         = 1'b1;

        valid_count    = 0;
        test_count     = 0;
    end
    endtask


    // Reset receiver
    task reset;
    begin
        @(negedge CLK_TB);
        RST_TB   = 1'b0;
        RX_IN_TB = 1'b1;

        repeat(2) @(negedge CLK_TB);

        RST_TB = 1'b1;
    end
    endtask


    // Transmit one UART bit
    task send_bit;
        input bit_value;
    begin

        @(negedge CLK_TB);

        RX_IN_TB = bit_value;

        // Hold the bit for PRESCALE clock periods
        repeat(PRESCALE_TB - 1)
            @(negedge CLK_TB);

    end
    endtask


    // Transmit complete UART frame
    task send_frame;
        input [7:0] rx_data;
        input       bad_parity;
        input       bad_stop;

        integer i;
        reg parity_bit;
    begin

        // START bit
        send_bit(1'b0);

        // Eight DATA bits - LSB first
        for(i = 0; i < 8; i = i + 1)
        begin
            send_bit(rx_data[i]);
        end

        // Optional PARITY bit
        if(PARITY_EN_TB)
        begin

            parity_bit = (^rx_data) ^ PARITY_TYPE_TB;

            if(bad_parity)
                parity_bit = ~parity_bit;

            send_bit(parity_bit);

        end

        // STOP bit
        if(bad_stop)
            send_bit(1'b0);
        else
            send_bit(1'b1);

        // Complete STOP period and return to IDLE
        @(negedge CLK_TB);
        RX_IN_TB = 1'b1;

    end
    endtask


    // Test one frame and check results
    task check;
        input [7:0] rx_data;
        input       parity_enable;
        input       parity_type;
        input [5:0] prescale;
        input       bad_parity;
        input       bad_stop;

        integer count_before;
        reg [7:0] previous_data;
        reg expect_valid;
    begin

        @(negedge CLK_TB);

        PARITY_EN_TB   = parity_enable;
        PARITY_TYPE_TB = parity_type;
        PRESCALE_TB    = prescale;

        count_before  = valid_count;
        previous_data = RX_OUT_TB;

        expect_valid = !(bad_stop || (parity_enable && bad_parity));

        // Transmit the frame
        send_frame(rx_data, bad_parity, bad_stop);

        // Allow time for 4x delayed validation
        repeat(4) @(negedge CLK_TB);

        test_count = test_count + 1;

        if(expect_valid)
        begin

            // Exactly one valid pulse expected
            // and the received byte must match
            if(valid_count !== count_before + 1 || RX_OUT_TB !== rx_data)
            begin
                $fatal(1,
                  "FAIL TC%0d: Expected RX=%h, got=%h, valid pulses=%0d",
                  test_count,
                  rx_data,
                  RX_OUT_TB,
                  valid_count - count_before);
            end

        end
        else
        begin

            // Invalid frame:
            // no valid pulse and previous data retained
            if(valid_count !== count_before || RX_OUT_TB !== previous_data)
            begin
                $fatal(1,
                  "FAIL TC%0d: Invalid frame accepted or RX_OUT changed",
                  test_count);
            end

        end

        $display(
            "PASS TC%0d: Data=%h, Prescale=%0d, Parity=%b, Type=%b, BadParity=%b, BadStop=%b",
            test_count,
            rx_data,
            prescale,
            parity_enable,
            parity_type,
            bad_parity,
            bad_stop
        );

    end
    endtask


    // Drive an independently timed frame. The next call can immediately
    // start another frame after exactly one stop bit.
    task send_timed_frame;
        input [7:0] data;
        input real bit_period;
        integer i;
    begin
        RX_IN_TB = 1'b0;
        #bit_period;
        for (i = 0; i < 8; i = i + 1)
        begin
            RX_IN_TB = data[i];
            #bit_period;
        end
        RX_IN_TB = 1'b1;
        #bit_period;
    end
    endtask

    task check_consecutive;
        input [5:0] prescale;
        input real phase;
        input real bit_period;
        integer count_before;
    begin
        @(negedge CLK_TB);
        PARITY_EN_TB = 1'b0;
        PRESCALE_TB = prescale;
        count_before = valid_count;
        #phase;
        send_timed_frame(8'h55, bit_period);
        send_timed_frame(8'hAA, bit_period);
        repeat (8) @(negedge CLK_TB);

        if (valid_count !== count_before + 2 || last_two_bytes !== 16'h55AA)
            $fatal(1, "Prescale %0d phase %0.2f ns period %0.2f ns: got %0d bytes, last two %h",
                   prescale, phase, bit_period, valid_count - count_before, last_two_bytes);
        test_count = test_count + 1;
    end
    endtask

    task check_unsupported_prescale;
        integer count_before;
        reg [7:0] previous_data;
    begin
        @(negedge CLK_TB);
        PARITY_EN_TB = 1'b0;
        PRESCALE_TB = 6'd0;
        count_before = valid_count;
        previous_data = RX_OUT_TB;
        send_timed_frame(8'h55, 40.0);
        repeat (8) @(negedge CLK_TB);
        if (valid_count !== count_before || RX_OUT_TB !== previous_data ||
            DUT.BIT_COUNT_EN !== 1'b0 || DUT.DATA_SAMPLE_EN !== 1'b0)
            $fatal(1, "Unsupported prescale did not keep the receiver idle");
        test_count = test_count + 1;
        check(8'h96, 1'b0, 1'b0, 6'd8, 1'b0, 1'b0);
    end
    endtask

    task check_frame_timing;
        input [5:0] prescale;
        real nominal_period;
    begin
        nominal_period = 5.0 * prescale;
        check_consecutive(prescale, 0.1, nominal_period);
        check_consecutive(prescale, 2.4, nominal_period * 0.98);
        check_consecutive(prescale, 2.6, nominal_period * 0.98);
        check_consecutive(prescale, 4.9, nominal_period * 1.02);
    end
    endtask

    task check_false_start;
        integer count_before;
        reg [7:0] previous_data;
    begin
        @(negedge CLK_TB);
        PARITY_EN_TB = 1'b0;
        PRESCALE_TB = 6'd4;
        count_before = valid_count;
        previous_data = RX_OUT_TB;
        RX_IN_TB = 1'b0;
        #5 RX_IN_TB = 1'b1;
        repeat (40) @(negedge CLK_TB);
        if (valid_count !== count_before || RX_OUT_TB !== previous_data)
            $fatal(1, "False start published a received byte");
        test_count = test_count + 1;
        check(8'h96, 1'b0, 1'b0, 6'd4, 1'b0, 1'b0);
    end
    endtask

    // Main test sequence
    initial
    begin

        $dumpfile("TOP_Rx_tb.vcd");
        $dumpvars(0, TOP_Rx_tb);

        initialize();
        reset();


        // Valid frames - no parity
        check(8'hA5, 1'b0, 1'b0, 6'd8, 1'b0, 1'b0);
        check(8'h3C, 1'b0, 1'b0, 6'd8, 1'b0, 1'b0);
        check(8'h00, 1'b0, 1'b0, 6'd8, 1'b0, 1'b0);
        check(8'hFF, 1'b0, 1'b0, 6'd8, 1'b0, 1'b0);
        check(8'h55, 1'b0, 1'b0, 6'd8, 1'b0, 1'b0);


        // Valid even parity
        check(8'hA5, 1'b1, 1'b0, 6'd8, 1'b0, 1'b0);

        // Valid odd parity
        check(8'h07, 1'b1, 1'b1, 6'd8, 1'b0, 1'b0);


        // Invalid parity
        check(8'hA5, 1'b1, 1'b0, 6'd8, 1'b1, 1'b0);

        // Parity disabled after previous parity error
        check(8'h3C, 1'b0, 1'b0, 6'd8, 1'b0, 1'b0);


        // Invalid STOP bit
        check(8'h3C, 1'b0, 1'b0, 6'd8, 1'b0, 1'b1);


        // Prescale = 4
        check(8'hA5, 1'b0, 1'b0, 6'd4, 1'b0, 1'b0);
        check(8'h55, 1'b1, 1'b0, 6'd4, 1'b0, 1'b0);


        // Prescale = 16
        check(8'h3C, 1'b0, 1'b0, 6'd16, 1'b0, 1'b0);


        // Prescale = 32
        check(8'hA5, 1'b1, 1'b1, 6'd32, 1'b0, 1'b0);


        check_frame_timing(6'd4);
        check_frame_timing(6'd8);
        check_frame_timing(6'd16);
        check_frame_timing(6'd32);
        check(8'hA5, 1'b1, 1'b0, 6'd4, 1'b1, 1'b0);
        check(8'h3C, 1'b0, 1'b0, 6'd4, 1'b0, 1'b1);
        check(8'hA5, 1'b1, 1'b0, 6'd16, 1'b1, 1'b0);
        check(8'h3C, 1'b0, 1'b0, 6'd16, 1'b0, 1'b1);
        check(8'hA5, 1'b1, 1'b0, 6'd32, 1'b1, 1'b0);
        check(8'h3C, 1'b0, 1'b0, 6'd32, 1'b0, 1'b1);
        check_false_start();
        check_unsupported_prescale();

        $display("PASS: %0d TOP_Rx frame tests completed", test_count);

        $finish;

    end

    // Clock generator - 200 MHz
    always #2.5 CLK_TB = ~CLK_TB;


    // Device Under Test
    TOP_Rx DUT
    (
        .RX_IN       (RX_IN_TB),
        .PARITY_EN   (PARITY_EN_TB),
        .PARITY_TYPE (PARITY_TYPE_TB),
        .PRESCALE    (PRESCALE_TB),
        .CLK         (CLK_TB),
        .RST         (RST_TB),

        .DATA_VALID  (DATA_VALID_TB),
        .RX_OUT      (RX_OUT_TB)
    );

endmodule
