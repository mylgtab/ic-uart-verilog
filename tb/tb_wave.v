`timescale 1ns/1ps
// Short loopback run that dumps a VCD for documentation screenshots.
module tb_wave;
    localparam integer CPB = 64;
    reg clk = 0, rst_n = 0, tx_start = 0;
    reg [7:0] tx_data = 8'h5A;
    wire tx_line, rx_valid, rx_err;
    wire [7:0] rx_data;
    wire [1:0] mode_out;

    uart_top_adapt #(.CLKS_PER_BIT(CPB)) dut (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start), .tx_data(tx_data),
        .tx_line(tx_line), .rx_data(rx_data), .rx_valid(rx_valid),
        .rx_err(rx_err), .mode_out(mode_out)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("results/wave.vcd");
        $dumpvars(0, tb_wave.dut);
        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);
        tx_start = 1; @(posedge clk); tx_start = 0;
        repeat (12*CPB) @(posedge clk);
        $display("rx_data=%02h rx_valid=%b mode=%0d", rx_data, rx_valid, mode_out);
        $finish;
    end
endmodule
