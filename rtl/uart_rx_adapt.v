// Adaptive-oversampling UART receiver.
//  - the start bit is always sampled 16 times to estimate channel noise
//  - the minority fraction selects the samples-per-bit: 1, 4 or 16
//  - CLKS_PER_BIT must be a multiple of 16
module uart_rx_adapt #(
    parameter integer CLKS_PER_BIT = 64,
    parameter integer PARITY       = 0
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    output reg        rx_err,
    output reg  [1:0] mode_out        // 0=1x, 1=4x, 2=16x (per frame)
);
    localparam integer STEP16 = CLKS_PER_BIT / 16;   // clocks between 16x samples

    localparam IDLE=3'd0, START=3'd1, DECIDE=3'd2, DATA=3'd3, PAR=3'd4, STOP=3'd5;

    reg [2:0]  state;
    reg [15:0] clk_cnt;
    reg [4:0]  sample_idx;
    reg [4:0]  ones;
    reg [2:0]  bit_idx;
    reg [7:0]  shift;
    reg        par_bit;
    reg [1:0]  n_idx;          // 0 -> 1 sample, 1 -> 4, 2 -> 16
    reg [15:0] step;           // clocks between samples for this frame
    reg [15:0] half_step;      // clocks to the middle of a bit
    reg        rx_meta, rx_sync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin rx_meta <= 1'b1; rx_sync <= 1'b1; end
        else begin rx_meta <= rx; rx_sync <= rx_meta; end
    end

    wire [4:0] n_samples = (n_idx == 2'd0) ? 5'd1 : (n_idx == 2'd1) ? 5'd4 : 5'd16;
    wire tick = (clk_cnt >= step - 1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; clk_cnt <= 0; sample_idx <= 0; ones <= 0; bit_idx <= 0;
            shift <= 0; par_bit <= 0; n_idx <= 2'd0; step <= STEP16;
            rx_data <= 0; rx_valid <= 1'b0; rx_err <= 1'b0; mode_out <= 2'd0;
        end else begin
            rx_valid <= 1'b0; rx_err <= 1'b0;
            case (state)
                IDLE: begin
                    clk_cnt <= 0; sample_idx <= 0; ones <= 0; bit_idx <= 0;
                    step <= STEP16; n_idx <= 2'd0;
                    if (rx_sync == 1'b0) state <= START;
                end
                START: begin
                    // 16 evenly spaced samples across the start bit
                    if (tick) begin
                        clk_cnt <= 0;
                        ones <= ones + rx_sync;
                        sample_idx <= sample_idx + 1;
                        if (sample_idx == 5'd15) begin
                            // reject a glitch that only looked like a start bit:
                            // a real start bit is low for the whole bit period
                            if ((ones + rx_sync) * 2 >= 5'd16) begin
                                state <= IDLE;
                                ones  <= 0;
                            end
                            // decide samples-per-bit from the minority fraction
                            else if (ones + rx_sync <= 5'd1) begin
                                step <= CLKS_PER_BIT; half_step <= CLKS_PER_BIT/2; n_idx <= 2'd0; mode_out <= 2'd0;
                            end else if (ones + rx_sync <= 5'd3) begin
                                step <= CLKS_PER_BIT/4; half_step <= CLKS_PER_BIT/8; n_idx <= 2'd1; mode_out <= 2'd1;
                            end else begin
                                step <= STEP16; half_step <= STEP16/2; n_idx <= 2'd2; mode_out <= 2'd2;
                            end
                            state <= DECIDE;
                        end
                    end else clk_cnt <= clk_cnt + 1;
                end
                DECIDE: begin
                    // move to the middle of the first data bit, then sample there
                    if (clk_cnt >= half_step - 1) begin
                        clk_cnt <= step - 1;    // next cycle is the first sample tick
                        sample_idx <= 0; ones <= 0; state <= DATA;
                    end else clk_cnt <= clk_cnt + 1;
                end
                DATA: begin
                    if (tick) begin
                        clk_cnt <= 0;
                        ones <= ones + rx_sync;
                        sample_idx <= sample_idx + 1;
                        if (sample_idx == n_samples - 1) begin
                            shift[bit_idx] <= (ones + rx_sync) * 2 >= n_samples;
                            ones <= 0; sample_idx <= 0;
                            if (bit_idx == 3'd7) state <= (PARITY == 0) ? STOP : PAR;
                            else bit_idx <= bit_idx + 1;
                        end
                    end else clk_cnt <= clk_cnt + 1;
                end
                PAR: begin
                    if (tick) begin
                        clk_cnt <= 0;
                        ones <= ones + rx_sync;
                        sample_idx <= sample_idx + 1;
                        if (sample_idx == n_samples - 1) begin
                            par_bit <= (ones + rx_sync) * 2 >= n_samples;
                            ones <= 0; sample_idx <= 0; state <= STOP;
                        end
                    end else clk_cnt <= clk_cnt + 1;
                end
                STOP: begin
                    if (tick) begin
                        clk_cnt <= 0;
                        ones <= ones + rx_sync;
                        sample_idx <= sample_idx + 1;
                        if (sample_idx == n_samples - 1) begin
                            rx_data <= shift;
                            if (PARITY == 1) rx_err <= (^(shift ^ par_bit)) ? 1'b1 : 1'b0;
                            else if (PARITY == 2) rx_err <= (^(shift ^ par_bit)) ? 1'b0 : 1'b1;
                            else rx_err <= 1'b0;
                            rx_valid <= 1'b1;
                            ones <= 0; sample_idx <= 0; state <= IDLE;
                        end
                    end else clk_cnt <= clk_cnt + 1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
