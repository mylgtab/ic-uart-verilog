`timescale 1ns/1ps
// One frame, per-clock trace to CSV for the waveform figure.
module tb_trace;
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

    integer fd, i;
    initial begin
        fd = $fopen("results/trace.csv", "w");
        $fwrite(fd, "t,tx,state,mode,rx_valid,rx_data\n");
        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);
        tx_start = 1; @(posedge clk); tx_start = 0;
        for (i = 0; i < 800; i = i + 1) begin
            @(posedge clk);
            $fwrite(fd, "%0d,%0d,%0d,%0d,%0d,%0d\n", i, tx_line, dut.u_rx.state, mode_out,
                    rx_valid, rx_data);
        end
        $fclose(fd);
        $finish;
    end
endmodule
