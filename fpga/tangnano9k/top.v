// Tang Nano 9K (GW1NR-9) UART echo with adaptive receiver.
//  - clock: 27 MHz on pin 52
//  - UART bridge (BL702): FPGA rx = pin 17, FPGA tx = pin 18
//  - LEDs show the selected sampling mode (active low on the board)
module top (
    input  wire       clk,
    input  wire       uart_rx,
    output wire       uart_tx,
    output wire [3:0] led
);
    localparam integer CLKS_PER_BIT = 234;   // 27 MHz / 115200 = 234.375

    wire [7:0] rx_data;
    wire       rx_valid, rx_err;
    wire [1:0] mode;

    reg  [7:0] tx_data;
    reg        tx_start;
    wire       tx_busy;

    uart_rx_adapt #(.CLKS_PER_BIT(CLKS_PER_BIT), .PARITY(0)) u_rx (
        .clk(clk), .rst_n(1'b1), .rx(uart_rx),
        .rx_data(rx_data), .rx_valid(rx_valid), .rx_err(rx_err), .mode_out(mode)
    );

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT), .PARITY(0)) u_tx (
        .clk(clk), .rst_n(1'b1), .tx_start(tx_start), .tx_data(tx_data),
        .tx(uart_tx), .tx_busy(tx_busy)
    );

    // echo: latch the received byte and send it back when the line is free
    always @(posedge clk) begin
        tx_start <= 1'b0;
        if (rx_valid && !tx_busy) begin
            tx_data  <= rx_data;
            tx_start <= 1'b1;
        end
    end

    // LEDs are active low on Tang Nano 9K
    assign led[0] = ~(mode == 2'd0);
    assign led[1] = ~(mode == 2'd1);
    assign led[2] = ~(mode == 2'd2);
    assign led[3] = ~rx_valid;
endmodule
