// UART receiver with 16x oversampling and majority vote.
// CLKS_PER_BIT must be a multiple of 16 (e.g. 64, 434 is NOT; use 432 or 448).
module uart_rx_os #(
    parameter integer CLKS_PER_BIT = 432,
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
    localparam integer SAMPLE_CLKS = CLKS_PER_BIT / OVERSAMPLE;  // clocks per sample
    localparam IDLE=3'd0, START=3'd1, DATA=3'd2, PAR=3'd3, STOP=3'd4;

    reg [2:0]  state;
    reg [15:0] clk_cnt;
    reg [4:0]  sample_idx;      // 0..OVERSAMPLE-1
    reg [4:0]  ones;            // popcount of current bit
    reg [2:0]  bit_idx;
    reg [7:0]  shift;
    reg        par_bit;
    reg        rx_meta, rx_sync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin rx_meta <= 1'b1; rx_sync <= 1'b1; end
        else begin rx_meta <= rx; rx_sync <= rx_meta; end
    end

    // count down SAMPLE_CLKS, then assert sample_tick
    wire sample_tick = (clk_cnt == SAMPLE_CLKS-1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; clk_cnt <= 0; sample_idx <= 0; ones <= 0;
            bit_idx <= 0; shift <= 0; par_bit <= 0;
            rx_data <= 0; rx_valid <= 1'b0; rx_err <= 1'b0;
        end else begin
            rx_valid <= 1'b0; rx_err <= 1'b0;
            if (sample_tick) clk_cnt <= 0; else clk_cnt <= clk_cnt + 1;

            case (state)
                IDLE: begin
                    clk_cnt <= 0; sample_idx <= 0; ones <= 0; bit_idx <= 0;
                    if (rx_sync == 1'b0) state <= START;
                end
                START: begin
                    // wait half a bit, then re-check to reject glitches
                    if (sample_tick) begin
                        if (clk_cnt == 0 && sample_idx == 0) sample_idx <= 1;
                        if (rx_sync == 1'b0 && (sample_idx + 1) >= OVERSAMPLE/2) begin
                            state <= DATA; sample_idx <= 0; ones <= 0; clk_cnt <= 0;
                        end else sample_idx <= sample_idx + 1;
                    end
                end
                DATA: begin
                    if (sample_tick) begin
                        ones <= ones + rx_sync;
                        sample_idx <= sample_idx + 1;
                        if (sample_idx == OVERSAMPLE-1) begin
                            shift[bit_idx] <= (ones + rx_sync >= OVERSAMPLE/2);
                            ones <= 0; sample_idx <= 0;
                            if (bit_idx == 3'd7) state <= (PARITY == 0) ? STOP : PAR;
                            else bit_idx <= bit_idx + 1;
                        end
                    end
                end
                PAR: begin
                    if (sample_tick) begin
                        ones <= ones + rx_sync;
                        sample_idx <= sample_idx + 1;
                        if (sample_idx == OVERSAMPLE-1) begin
                            par_bit <= (ones + rx_sync >= OVERSAMPLE/2);
                            ones <= 0; sample_idx <= 0;
                            state <= STOP;
                        end
                    end
                end
                STOP: begin
                    if (sample_tick) begin
                        ones <= ones + rx_sync;
                        sample_idx <= sample_idx + 1;
                        if (sample_idx == OVERSAMPLE-1) begin
                            rx_data <= shift;
                            if (PARITY == 1) rx_err <= (^(shift ^ par_bit)) ? 1'b1 : 1'b0;
                            else if (PARITY == 2) rx_err <= (^(shift ^ par_bit)) ? 1'b0 : 1'b1;
                            else rx_err <= 1'b0;
                            rx_valid <= 1'b1;
                            ones <= 0; sample_idx <= 0; state <= IDLE;
                        end
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
