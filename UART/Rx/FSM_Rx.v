module FSM_RX
    (
        input wire           rx_in,
        input wire           parity_en,
        input wire           parity_error,
        input wire           start_error,
        input wire           stop_error,
        input wire [2:0]     bit_count,
        input wire           bit_done,
        input wire [4:0]     edge_count,
        input wire           last_data_bit,
        input wire           clk,
        input wire           rst,
        input wire [5:0]     prescale,

        output reg         parity_check_en,
        output reg         start_check_en,
        output reg         stop_check_en,
        output reg         data_valid,
        output reg         deserializer_en,
        output reg         data_phase,
        output reg         bit_count_en,
        output reg         data_sample_en
    );

    localparam [2:0] IDLE   = 3'b000,
                     START  = 3'b001,
                     DATA   = 3'b010,
                     PARITY = 3'b011,
                     STOP   = 3'b111;

    reg [2:0] next_state, current_state;
    reg rx_previous;
    reg stop_check_pending;

    wire start_edge = rx_previous && !rx_in;
    wire valid_prescale = (prescale == 6'd4) || (prescale == 6'd8) ||
                          (prescale == 6'd16) || (prescale == 6'd32);
    // Check one clock after the sampler registers the bit.
    wire [4:0] check_position = (prescale == 6'd4) ? 5'd2 :
                                (prescale[5:1] + 5'd1);

    always @(posedge clk or negedge rst)
    begin
        if (!rst)
        begin
            current_state <= IDLE;
            rx_previous <= 1'b1;
            stop_check_pending <= 1'b0;
        end
        else
        begin
            current_state <= next_state;
            rx_previous <= rx_in;
            stop_check_pending <= stop_check_en;
        end
    end

    always @(*)
    begin
        next_state          = IDLE;
        parity_check_en     = 1'b0;
        start_check_en      = 1'b0;
        stop_check_en       = 1'b0;
        data_valid          = 1'b0;
        deserializer_en     = 1'b0;
        data_phase          = 1'b0;
        bit_count_en        = 1'b0;
        data_sample_en      = 1'b0;

        if (valid_prescale)
        begin
            data_valid = stop_check_pending && !stop_error &&
                         (!parity_en || !parity_error);

            case (current_state)
                IDLE:
                begin
                    if (start_edge)
                        next_state = START;
                end
                START:
                begin
                    next_state = START;
                    bit_count_en = 1'b1;
                    data_sample_en = 1'b1;
                    start_check_en = (edge_count == check_position);

                    if (bit_done)
                        next_state = start_error ? IDLE : DATA;
                end
                DATA:
                begin
                    next_state = DATA;
                    bit_count_en = 1'b1;
                    data_sample_en = 1'b1;
                    data_phase = 1'b1;
                    deserializer_en = bit_done;

                    if (last_data_bit)
                        next_state = parity_en ? PARITY : STOP;
                end
                PARITY:
                begin
                    next_state = PARITY;
                    bit_count_en = 1'b1;
                    data_sample_en = 1'b1;
                    parity_check_en = (edge_count == check_position);

                    if (bit_done)
                        next_state = STOP;
                end
                STOP:
                begin
                    next_state = STOP;
                    bit_count_en = 1'b1;
                    data_sample_en = 1'b1;

                    if (edge_count == check_position)
                    begin
                        stop_check_en = 1'b1;
                        // Reset the bit counter as soon as the stop sample
                        // is ready, so the next start can set its own phase.
                        bit_count_en = 1'b0;
                        data_sample_en = 1'b0;
                        next_state = start_edge ? START : IDLE;
                    end
                end
                default:
                    next_state = IDLE;
            endcase
        end
    end

endmodule
