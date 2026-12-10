// UART receiver, 8N1 with 16x oversampling and majority vote.
// Every bit is sampled at the centres of its 16 sub-intervals: t_i = (i+0.5)*CPB/16.
module uart_rx_os #(
    parameter integer CLKS_PER_BIT = 64,
    parameter integer OVERSAMPLE   = 16,
    parameter integer PARITY       = 0
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    output reg        rx_err
);
    localparam integer STEP = CLKS_PER_BIT / OVERSAMPLE;   // clocks per sub-interval
    localparam integer HALF = CLKS_PER_BIT / 2;
    localparam IDLE=3'd0, SYNC=3'd1, ALIGN=3'd6, DATA=3'd2, PAR=3'd3, STOP=3'd4;

    reg [2:0]  state;
    reg [15:0] bit_clk;        // 0 .. CLKS_PER_BIT-1 inside the current bit
    reg [4:0]  sample_idx;
    reg [4:0]  ones;
    reg [2:0]  bit_idx;
    reg [7:0]  shift;
    reg        par_bit;
    reg        rx_meta, rx_sync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin rx_meta <= 1'b1; rx_sync <= 1'b1; end
        else begin rx_meta <= rx; rx_sync <= rx_meta; end
    end

    wire done_bit = (bit_clk == CLKS_PER_BIT - 1);
    wire bit_val  = (ones + rx_sync) * 2 >= OVERSAMPLE;   // majority over this bit

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; bit_clk <= 0; sample_idx <= 0; ones <= 0; bit_idx <= 0;
            shift <= 0; par_bit <= 0; rx_data <= 0; rx_valid <= 1'b0; rx_err <= 1'b0;
        end else begin
            rx_valid <= 1'b0; rx_err <= 1'b0;
            case (state)
                IDLE: begin
                    bit_clk <= 0;
                    if (rx_sync == 1'b0) begin
                        state <= SYNC;
                    end
                end
                SYNC: begin
                    // wait half a bit, then confirm the start bit is still low
                    if (bit_clk == HALF - 1) begin
                        bit_clk <= 0;
                        if (rx_sync == 1'b0) begin
                            state <= ALIGN; bit_clk <= 0;
                        end else state <= IDLE;
                    end else bit_clk <= bit_clk + 1;
                end
                ALIGN: begin
                    // finish the start bit so that DATA begins at data bit 0
                    if (bit_clk == HALF - 1) begin
                        bit_clk <= 0; sample_idx <= 0; ones <= 0; bit_idx <= 0;
                        state <= DATA;
                    end else bit_clk <= bit_clk + 1;
                end
                DATA: begin
                    // accumulate the 16 sub-interval samples of this bit
                    if (sample_idx < OVERSAMPLE) begin
                        if (bit_clk == (sample_idx * STEP + STEP/2)) begin
                            ones <= ones + rx_sync;
                            sample_idx <= sample_idx + 1;
                        end
                    end
                    if (done_bit) begin
                        bit_clk <= 0;
                        shift[bit_idx] <= bit_val;
                        ones <= 0; sample_idx <= 0;
                        if (bit_idx == 3'd7) state <= (PARITY == 0) ? STOP : PAR;
                        else bit_idx <= bit_idx + 1;
                    end else bit_clk <= bit_clk + 1;
                end
                PAR: begin
                    if (sample_idx < OVERSAMPLE) begin
                        if (bit_clk == (sample_idx * STEP + STEP/2)) begin
                            ones <= ones + rx_sync;
                            sample_idx <= sample_idx + 1;
                        end
                    end
                    if (done_bit) begin
                        bit_clk <= 0; par_bit <= bit_val;
                        ones <= 0; sample_idx <= 0; state <= STOP;
                    end else bit_clk <= bit_clk + 1;
                end
                STOP: begin
                    if (done_bit) begin
                        bit_clk <= 0;
                        rx_data <= shift;
                        if (PARITY == 1) rx_err <= (^(shift ^ par_bit)) ? 1'b1 : 1'b0;
                        else if (PARITY == 2) rx_err <= (^(shift ^ par_bit)) ? 1'b0 : 1'b1;
                        else rx_err <= 1'b0;
                        rx_valid <= 1'b1;
                        state <= IDLE;
                    end else bit_clk <= bit_clk + 1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
