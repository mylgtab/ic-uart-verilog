// Loopback with oversampling receiver (for comparison against uart_top)
module uart_top_os #(
    parameter integer CLKS_PER_BIT = 432,
    parameter integer OVERSAMPLE   = 16,
    parameter integer PARITY       = 0
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output wire       tx_line,
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    output reg        rx_err
);
    wire tx_busy;
    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT), .PARITY(PARITY)) u_tx (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start),
        .tx_data(tx_data), .tx(tx_line), .tx_busy(tx_busy)
    );
    uart_rx_os #(.CLKS_PER_BIT(CLKS_PER_BIT), .OVERSAMPLE(OVERSAMPLE), .PARITY(PARITY)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx(tx_line),
        .rx_data(rx_data), .rx_valid(rx_valid), .rx_err(rx_err)
    );
endmodule
