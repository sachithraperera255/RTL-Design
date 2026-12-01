`timescale 1ns/1ps

module FSM_RX_tb ();

    reg             rx_in_tb;
    reg             parity_en_tb;
    reg             parity_error_tb;
    reg             start_error_tb;
    reg             stop_error_tb;
    reg [2:0]       bit_count_tb;
    reg             bit_done_tb;
    reg [4:0]       edge_count_tb;
    reg             last_data_bit_tb;
    reg             clk_tb;
    reg             rst_tb;
    reg [5:0]       prescale_tb;

    wire            parity_check_en_tb;
    wire            start_check_en_tb;
    wire            stop_check_en_tb;
    wire            data_valid_tb;
    wire            deserializer_en_tb;
    wire            data_phase_tb;
    wire            bit_count_en_tb;
    wire            data_sample_en_tb;
    wire [2:0]      current_state_tb;

    assign current_state_tb = DUT.current_state;

    localparam [2:0]    IDLE    = 3'b000,
                        START   = 3'b001,
                        DATA    = 3'b010,
                        PARITY  = 3'b011,
                        STOP    = 3'b111;

    // Output order matches the concatenation in state_check.
    localparam [7:0]    QUIET           = 8'h00,
                        SAMPLE          = 8'h03,
                        DATA_SAMPLE     = 8'h07,
                        SHIFT_DATA      = 8'h0f,
                        VALID           = 8'h10,
                        CHECK_STOP      = 8'h23,
                        CHECK_START     = 8'h43,
                        CHECK_PARITY    = 8'h83;

    integer step_count = 0;



    task initialize;
    begin
        rx_in_tb            = 1'b1; // why 1'b1? because TX idle state is HIGH 
        parity_en_tb        = 1'b0;
        parity_error_tb     = 1'b0;
        start_error_tb      = 1'b0;
        stop_error_tb       = 1'b0;
        bit_count_tb        = 3'd0;
        bit_done_tb         = 1'b0;
        edge_count_tb       = 5'd0;
        last_data_bit_tb    = 1'b0;
        clk_tb              = 1'b1;
        rst_tb              = 1'b1;
        prescale_tb         = 6'd8;
    end
    endtask

    task reset;
    begin
        @(negedge clk_tb)
        rst_tb = 1'b0; // Reset is active

        repeat(2) @(negedge clk_tb)
        rst_tb = 1'b1;

    end
    endtask

    task state_check;
        input       rx_level;
        input [4:0] edge_number;
        input [2:0] bit_number;
        input       end_of_bit;
        input       final_data_bit;
        input [7:0] expected_outputs;
        input [2:0] expected_state;
        reg   [7:0] actual_outputs;
    begin
        @(negedge clk_tb);
        rx_in_tb         = rx_level;
        edge_count_tb    = edge_number;
        bit_count_tb     = bit_number;
        bit_done_tb      = end_of_bit;
        last_data_bit_tb = final_data_bit;

        // Check the outputs for the current state before the state register advances.
        step_count = step_count + 1;
        #1;
        actual_outputs = {parity_check_en_tb, start_check_en_tb, stop_check_en_tb,
                          data_valid_tb, deserializer_en_tb, data_phase_tb,
                          bit_count_en_tb, data_sample_en_tb};
        if (actual_outputs !== expected_outputs)
            $fatal(1, "Step %0d, prescale %0d, state %b, edge %0d: outputs expected %b, got %b",
                   step_count, prescale_tb, current_state_tb, edge_number,
                   expected_outputs, actual_outputs);

        @(posedge clk_tb);
        #1;
        if (current_state_tb !== expected_state)
            $fatal(1, "Step %0d, prescale %0d, edge %0d: state expected %b, got %b",
                   step_count, prescale_tb, edge_number, expected_state, current_state_tb);
    end
    endtask

    task check_frame;
        input [5:0] prescale;
        input       enable_parity;
        input       bad_start;
        input       bad_parity;
        input       bad_stop;
        reg         is_4x;
        reg [4:0]   midpoint;
        reg [4:0]   final_edge;
        reg [2:0]   after_start;
        reg [2:0]   after_data;
        reg [7:0]   frame_valid;
        integer     bit_index;
    begin
        reset();
        prescale_tb     = prescale;
        parity_en_tb    = enable_parity;
        start_error_tb  = bad_start;
        parity_error_tb = bad_parity;
        stop_error_tb   = bad_stop;
        is_4x           = prescale == 6'd4;
        midpoint        = is_4x ? 5'd3 : (prescale / 2 + 2);
        final_edge      = prescale - 1;
        after_start     = bad_start ? IDLE : DATA;
        after_data      = enable_parity ? PARITY : STOP;
        frame_valid     = (!bad_stop && (!enable_parity || !bad_parity)) ? VALID : QUIET;

        state_check(1'b1, 5'd0, 3'd0, 1'b0, 1'b0, QUIET, IDLE);
        state_check(1'b0, 5'd0, 3'd0, 1'b0, 1'b0, QUIET, START);
        state_check(1'b0, 5'd0, 3'd0, 1'b0, 1'b0, SAMPLE, START);
        state_check(1'b0, midpoint, 3'd0, is_4x, 1'b0, CHECK_START, START);
        state_check(1'b1, is_4x ? 5'd0 : final_edge, 3'd0, !is_4x, 1'b0,
                    SAMPLE, after_start);

        if (!bad_start)
        begin
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1)
            begin
                state_check(bit_index[0], 5'd0, bit_index[2:0], 1'b0, 1'b0,
                            DATA_SAMPLE, DATA);
                state_check(bit_index[0], final_edge, bit_index[2:0], 1'b1,
                            bit_index == 7, SHIFT_DATA, (bit_index == 7) ? after_data : DATA);
            end

            if (enable_parity)
            begin
                state_check(1'b1, 5'd0, 3'd0, 1'b0, 1'b0, SAMPLE, PARITY);
                state_check(1'b1, midpoint, 3'd0, is_4x, 1'b0, CHECK_PARITY,
                            is_4x ? STOP : PARITY);
                if (!is_4x)
                    state_check(1'b1, final_edge, 3'd0, 1'b1, 1'b0, SAMPLE, STOP);
            end

            state_check(1'b1, 5'd0, 3'd0, 1'b0, 1'b0, SAMPLE, STOP);
            state_check(1'b1, midpoint, 3'd0, is_4x, 1'b0, CHECK_STOP, is_4x ? IDLE : STOP);
            if (is_4x)
                state_check(1'b1, 5'd0, 3'd0, 1'b0, 1'b0, frame_valid, IDLE);
            else
                state_check(1'b1, final_edge, 3'd0, 1'b1, 1'b0, SAMPLE | frame_valid, IDLE);
        end
        state_check(1'b1, 5'd0, 3'd0, 1'b0, 1'b0, QUIET, IDLE);
    end
    endtask

    initial
    begin

        $dumpfile("FSM_RX.vcd");
        $dumpvars;

        initialize();

        // Arguments after prescale are parity enable, start error, parity error, stop error.
        check_frame(6'd4,  1'b0, 1'b0, 1'b1, 1'b0);
        check_frame(6'd4,  1'b1, 1'b0, 1'b0, 1'b0);
        check_frame(6'd4,  1'b0, 1'b1, 1'b0, 1'b0);
        check_frame(6'd4,  1'b1, 1'b0, 1'b1, 1'b0);
        check_frame(6'd4,  1'b0, 1'b0, 1'b0, 1'b1);
        check_frame(6'd8,  1'b0, 1'b0, 1'b1, 1'b0);
        check_frame(6'd8,  1'b0, 1'b1, 1'b0, 1'b0);
        check_frame(6'd16, 1'b1, 1'b0, 1'b0, 1'b0);
        check_frame(6'd16, 1'b1, 1'b0, 1'b1, 1'b0);
        check_frame(6'd32, 1'b0, 1'b0, 1'b0, 1'b0);
        check_frame(6'd32, 1'b0, 1'b0, 1'b0, 1'b1);

        $display("PASS: %0d FSM state and output checks", step_count);
        $finish;

    end


	always #2.5 clk_tb = ~clk_tb;

    FSM_RX DUT
    (
        .rx_in(rx_in_tb),
        .parity_en(parity_en_tb),
        .parity_error(parity_error_tb),
        .start_error(start_error_tb),
        .stop_error(stop_error_tb),
        .bit_count(bit_count_tb),
        .bit_done(bit_done_tb),
        .edge_count(edge_count_tb),
        .last_data_bit(last_data_bit_tb),
        .clk(clk_tb),
        .rst(rst_tb),
        .prescale(prescale_tb),

        .parity_check_en(parity_check_en_tb),
        .start_check_en(start_check_en_tb),
        .stop_check_en(stop_check_en_tb),
        .data_valid(data_valid_tb),
        .deserializer_en(deserializer_en_tb),
        .data_phase(data_phase_tb),
        .bit_count_en(bit_count_en_tb),
        .data_sample_en(data_sample_en_tb)
    );
    
endmodule