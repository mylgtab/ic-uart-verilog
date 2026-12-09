// UART transmitter front-end with a 16-deep TX FIFO.
// Write bytes to wr_en/wr_data; the transmitter drains the FIFO automatically.
module uart_tx_fifo #(
    parameter integer CLKS_PER_BIT = 434,
    parameter integer PARITY       = 0,
    parameter integer DEPTH        = 16
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       wr_en,
    input  wire [7:0] wr_data,
    output wire       tx,
    output wire       tx_busy,
    output wire       fifo_full,
    output wire       fifo_empty
);
    wire [7:0] rd_data;
    reg        tx_start;
    reg        rd_en;

    fifo_sync #(.DATA_W(8), .DEPTH(DEPTH)) u_fifo (
        .clk(clk), .rst_n(rst_n),
        .wr_en(wr_en), .wr_data(wr_data),
        .rd_en(rd_en), .rd_data(rd_data),
        .full(fifo_full), .empty(fifo_empty),
        .count()
    );

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT), .PARITY(PARITY)) u_tx (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start),
        .tx_data(rd_data), .tx(tx), .tx_busy(tx_busy)
    );

    // Pop one byte whenever the transmitter is idle and the FIFO has data.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_start <= 1'b0; rd_en <= 1'b0;
        end else begin
            tx_start <= 1'b0; rd_en <= 1'b0;
            if (!tx_busy && !fifo_empty && !tx_start) begin
                tx_start <= 1'b1;
                rd_en    <= 1'b1;
            end
        end
    end
endmodule
