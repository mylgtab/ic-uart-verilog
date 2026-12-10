`timescale 1ns/1ps
module tb_dbg2;
    localparam integer CPB = 64;
    reg clk = 0, rst_n = 0, tx_start = 0;
    reg [7:0] tx_data = 8'h5A;
    wire tx_raw, tx_busy;
    uart_tx #(.CLKS_PER_BIT(CPB)) u_tx(.clk(clk),.rst_n(rst_n),.tx_start(tx_start),.tx_data(tx_data),.tx(tx_raw),.tx_busy(tx_busy));
    always #5 clk = ~clk;
    integer i;
    initial begin
        $display("start t=%0t", $time); $fflush;
        repeat(5) @(posedge clk); rst_n = 1; repeat(5) @(posedge clk);
        for (i = 0; i < 2; i = i + 1) begin
            $display("i=%0d pulse t=%0t busy=%b", i, $time, tx_busy); $fflush;
            tx_start = 1; @(posedge clk); tx_start = 0;
            $display("after pulse t=%0t busy=%b", $time, tx_busy); $fflush;
            repeat (2*CPB) @(posedge clk);
            $display("after wait t=%0t busy=%b", $time, tx_busy); $fflush;
        end
        $finish;
    end
endmodule
