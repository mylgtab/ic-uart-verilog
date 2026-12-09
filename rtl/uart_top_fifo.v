// Loopback with TX FIFO (burst writes) and 1x receiver
module uart_top_fifo #(
    parameter integer CLKS_PER_BIT = 434,
    parameter integer PARITY       = 0
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       wr_en,
    input  wire [7:0] wr_data,
    output wire       tx_line,
    output wire       tx_busy,
    output wire       fifo_full,
    output wire       fifo_empty,
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    output reg        rx_err
);
    uart_tx_fifo #(.CLKS_PER_BIT(CLKS_PER_BIT), .PARITY(PARITY)) u_tx (
        .clk(clk), .rst_n(rst_n), .wr_en(wr_en), .wr_data(wr_data),
        .tx(tx_line), .tx_busy(tx_busy),
        .fifo_full(fifo_full), .fifo_empty(fifo_empty)
    );
    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT), .PARITY(PARITY)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx(tx_line),
        .rx_data(rx_data), .rx_valid(rx_valid), .rx_err(rx_err)
    );
endmodule
