`timescale 1ns/1ps
// Burst-write test: push 16 bytes back-to-back, expect all 16 back in order.
module tb_uart_fifo;
    parameter integer PARITY = 0;
    localparam integer CPB = 16;
    localparam integer N   = 16;
    reg clk = 0, rst_n = 0, wr_en = 0;
    reg [7:0] wr_data = 0;
    wire tx_line, tx_busy, fifo_full, fifo_empty, rx_valid, rx_err;
    wire [7:0] rx_data;

    uart_top_fifo #(.CLKS_PER_BIT(CPB), .PARITY(PARITY)) dut (
        .clk(clk), .rst_n(rst_n), .wr_en(wr_en), .wr_data(wr_data),
        .tx_line(tx_line), .tx_busy(tx_busy),
        .fifo_full(fifo_full), .fifo_empty(fifo_empty),
        .rx_data(rx_data), .rx_valid(rx_valid), .rx_err(rx_err)
    );

    always #5 clk = ~clk;

    integer i, errors = 0, received = 0, err_seen = 0;
    reg [7:0] expected [0:N-1];
    integer seed = 32'h0BAD_F00D;

    initial begin
        for (i = 0; i < N; i = i + 1) expected[i] = $random(seed);
    end

    always @(posedge clk) begin
        if (rx_valid && rx_err) err_seen = err_seen + 1;
        if (rx_valid && !rx_err) begin
            if (received < N && rx_data !== expected[received]) begin
                $display("FAIL: byte %0d expected %02h got %02h", received, expected[received], rx_data);
                errors = errors + 1;
            end
            received = received + 1;
        end
    end

    initial begin
        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);
        // burst-write 16 bytes, one per clock
        for (i = 0; i < N; i = i + 1) begin
            wr_data = expected[i];
            wr_en = 1;
            @(posedge clk);
        end
        wr_en = 0;
        // wait for the FIFO to drain and all bytes to come back
        wait (fifo_empty == 1'b1);
        repeat (30*CPB) @(posedge clk);
        $display("---------------------------------------");
        $display("fifo parity=%0d sent=%0d received=%0d data_errors=%0d parity_errors=%0d",
                 PARITY, N, received, errors, err_seen);
        if (errors == 0 && received == N && err_seen == 0) $display("RESULT: PASS");
        else $display("RESULT: FAIL");
        $finish;
    end
endmodule
