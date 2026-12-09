// UART receiver, 8N1, samples at mid-bit
module uart_rx #(
    parameter integer CLKS_PER_BIT = 434
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_valid
);
    localparam IDLE=2'd0, START=2'd1, DATA=2'd2, STOP=2'd3;
    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shift;
    // two-flop synchroniser for the asynchronous rx pin
    reg        rx_meta, rx_sync;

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
            rx_data <= 0; rx_valid <= 1'b0;
        end else begin
            rx_valid <= 1'b0;
            case (state)
                IDLE: begin
                    clk_cnt <= 0; bit_idx <= 0;
                    if (rx_sync == 1'b0) state <= START;   // start bit edge
                end
                START: begin
                    if (clk_cnt == CLKS_PER_BIT/2) begin
                        clk_cnt <= 0;
                        if (rx_sync == 1'b0) state <= DATA; else state <= IDLE; // glitch check
                    end else clk_cnt <= clk_cnt + 1;
                end
                DATA: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 0; shift[bit_idx] <= rx_sync;
                        if (bit_idx == 3'd7) state <= STOP;
                        else bit_idx <= bit_idx + 1;
                    end else clk_cnt <= clk_cnt + 1;
                end
                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 0;
                        rx_data <= shift; rx_valid <= 1'b1; state <= IDLE;
                    end else clk_cnt <= clk_cnt + 1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
