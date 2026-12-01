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

    initial 
    begin

        $dumpfile("FSM_RX.vcd");
        $dumpvars;

        initial();

        reset();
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