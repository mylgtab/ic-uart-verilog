// UART receiver: 8N1 with optional parity check
// PARITY: 0 = none, 1 = even, 2 = odd
module uart_rx #(
    parameter integer CLKS_PER_BIT = 434,
    parameter integer PARITY       = 0
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    output reg        rx_err
);
    localparam IDLE=3'd0, START=3'd1, DATA=3'd2, PAR=3'd3, STOP=3'd4;
    reg [2:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shift;
    reg        par_bit;
    reg        rx_meta, rx_sync;      // two-flop synchroniser

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_meta <= 1'b1; rx_sync <= 1'b1;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; clk_cnt <= 0; bit_idx <= 0; shift <= 0;
            rx_data <= 0; rx_valid <= 1'b0; rx_err <= 1'b0; par_bit <= 1'b0;
        end else begin
            rx_valid <= 1'b0; rx_err <= 1'b0;
            case (state)
                IDLE: begin
                    clk_cnt <= 0; bit_idx <= 0;
                    if (rx_sync == 1'b0) state <= START;
                end
                START: begin
                    if (clk_cnt == CLKS_PER_BIT/2) begin
                        clk_cnt <= 0;
                        if (rx_sync == 1'b0) state <= DATA; else state <= IDLE;
                    end else clk_cnt <= clk_cnt + 1;
                end
                DATA: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 0; shift[bit_idx] <= rx_sync;
                        if (bit_idx == 3'd7) state <= (PARITY == 0) ? STOP : PAR;
                        else bit_idx <= bit_idx + 1;
                    end else clk_cnt <= clk_cnt + 1;
                end
                PAR: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 0;
                        par_bit <= rx_sync;
                        state <= STOP;
                    end else clk_cnt <= clk_cnt + 1;
                end
                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 0;
                        rx_data  <= shift;
                        // parity check (only when enabled)
                        if (PARITY == 1) rx_err <= (^(shift ^ par_bit)) ? 1'b1 : 1'b0;
                        else if (PARITY == 2) rx_err <= (^(shift ^ par_bit)) ? 1'b0 : 1'b1;
                        else rx_err <= 1'b0;
                        rx_valid <= 1'b1;
                        state <= IDLE;
                    end else clk_cnt <= clk_cnt + 1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
