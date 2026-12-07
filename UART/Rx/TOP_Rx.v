module TOP_Rx
    (
        input wire          RX_IN,
        input wire          PARITY_EN,
        input wire          PARITY_TYPE,
        input wire [5:0]    PRESCALE,
        input wire          CLK,
        input wire          RST,

        output reg          DATA_VALID,
        output reg [7:0]    RX_OUT
    );


    // Internal wires
    wire        PARITY_CHECK_EN, START_CHECK_EN, STOP_CHECK_EN, DESERIAL_EN;
    wire        PARITY_ERR, START_ERR, STOP_ERR, SAMPLED_BIT;
    wire        DATA_PHASE, BIT_COUNT_EN, DATA_SAMPLE_EN, BIT_DONE, LAST_BIT;
    wire [2:0]  BIT_CNT;
    wire [4:0]  EDGE_CNT;
    // Edge zero is counted one clock after start detection.
    wire [4:0]  SAMPLE_EDGE = EDGE_CNT + 5'd1;

    // Internal received data and validity
    wire [7:0] RX_DATA;
    wire DATA_VALID_INT;
    (* ASYNC_REG = "TRUE" *) reg rx_meta, rx_sync;

    always @(posedge CLK or negedge RST)
    begin
        if (!RST)
            {rx_sync, rx_meta} <= 2'b11;
        else
            {rx_sync, rx_meta} <= {rx_meta, RX_IN};
    end

    // module_name inst_name

    FSM_RX FSM_RX_inst
    (
        // Inputs
        .rx_in                  (rx_sync),
        .parity_en              (PARITY_EN),
        .parity_error           (PARITY_ERR),
        .start_error            (START_ERR),
        .stop_error             (STOP_ERR),
        .bit_count              (BIT_CNT),
        .bit_done               (BIT_DONE),
        .edge_count             (EDGE_CNT),
        .last_data_bit          (LAST_BIT),
        .clk                    (CLK),
        .rst                    (RST),
        .prescale               (PRESCALE),

        // Outputs
        .parity_check_en        (PARITY_CHECK_EN),
        .start_check_en         (START_CHECK_EN),
        .stop_check_en          (STOP_CHECK_EN),
        .data_valid             (DATA_VALID_INT),
        .deserializer_en        (DESERIAL_EN),
        .data_phase             (DATA_PHASE),
        .bit_count_en           (BIT_COUNT_EN),
        .data_sample_en         (DATA_SAMPLE_EN)
    );


    edge_bit_counter edge_bit_counter_inst
    (
        .clk                (CLK),
        .rst                (RST),
        .enable             (BIT_COUNT_EN),
        .data_phase         (DATA_PHASE),
        .Prescale           (PRESCALE),

        .edge_cnt           (EDGE_CNT),
        .bit_cnt            (BIT_CNT),
        .bit_done           (BIT_DONE),
        .last_data_bit      (LAST_BIT)
    );


    data_sample data_sample_inst
    (
        .rx_in              (rx_sync),
        .prescale           (PRESCALE),
        .edge_cnt           (SAMPLE_EDGE),
        .clk                (CLK),
        .rst                (RST),
        .data_sample_en     (DATA_SAMPLE_EN),

        .sample_bit         (SAMPLED_BIT)
    );

    deserializer deserializer_inst
    (
        .sample_bit         (SAMPLED_BIT),
        .deserial_en        (DESERIAL_EN),
        .clk                (CLK),
        .rst                (RST),

        .rx_out             (RX_DATA)
    );

    stop_bit stop_bit_inst
    (
        .sample_bit         (SAMPLED_BIT),
        .stop_check_en      (STOP_CHECK_EN),
        .clk                (CLK),
        .rst                (RST),

        .stop_error         (STOP_ERR)
    );

    start_check start_check_inst
    (
        .sample_bit          (SAMPLED_BIT),
        .start_check_en      (START_CHECK_EN),
        .clk                 (CLK),
        .rst                 (RST),

        .start_error         (START_ERR)
    );

    parity_check parity_check_inst
    (
        .parity_type            (PARITY_TYPE),
        .parity_check_en        (PARITY_CHECK_EN),
        .sample_bit             (SAMPLED_BIT),
        .rx_out                 (RX_DATA),
        .clk                    (CLK),
        .rst                    (RST),

        .parity_error           (PARITY_ERR)
    );

    always @(posedge CLK or negedge RST)
    begin
        if(!RST)
        begin
            RX_OUT     <= 8'd0;
            DATA_VALID <= 1'b0;
        end
        else
        begin
            DATA_VALID <= DATA_VALID_INT;

            if(DATA_VALID_INT)
            begin
                RX_OUT <= RX_DATA;
            end
        end
    end

endmodule
