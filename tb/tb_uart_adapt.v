`timescale 1ns/1ps
// Adaptive receiver test: clean loopback, expect mode=0 (1x) and all bytes correct.
module tb_uart_adapt;
    parameter integer PARITY = 0;
    localparam integer CPB = 64;
    reg clk = 0, rst_n = 0, tx_start = 0;
    reg [7:0] tx_data = 0;
    wire tx_line, rx_valid, rx_err;
    wire [7:0] rx_data;
    wire [1:0] mode_out;

    uart_top_adapt #(.CLKS_PER_BIT(CPB), .PARITY(PARITY)) dut (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start), .tx_data(tx_data),
        .tx_line(tx_line), .rx_data(rx_data), .rx_valid(rx_valid),
        .rx_err(rx_err), .mode_out(mode_out)
    );

    always #5 clk = ~clk;

    integer total = 104, errors = 0, received = 0, err_seen = 0, i;
    reg [7:0] expected [0:103];
    integer seed = 32'h1234_5678;

    initial begin
        expected[0] = 8'h55; expected[1] = 8'hA3;
        expected[2] = 8'h00; expected[3] = 8'hFF;
        for (i = 0; i < 100; i = i + 1) expected[4+i] = $random(seed);
    end

    always @(posedge clk) begin
        if (rx_valid && rx_err) err_seen = err_seen + 1;
        if (rx_valid && !rx_err) begin
            if (rx_data !== expected[received]) begin
                if (errors < 10) $display("FAIL: byte %0d expected %02h got %02h", received, expected[received], rx_data);
                errors = errors + 1;
            end
            received = received + 1;
        end
    end

    initial begin
        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);
        for (i = 0; i < total; i = i + 1) begin
            tx_data = expected[i];
            tx_start = 1;
            @(posedge clk);
            tx_start = 0;
            wait (dut.tx_busy == 1'b0);
            repeat (2*CPB) @(posedge clk);
        end
        repeat (20*CPB) @(posedge clk);
        $display("---------------------------------------");
        $display("adapt parity=%0d mode=%0d sent=%0d received=%0d data_errors=%0d parity_errors=%0d",
                 PARITY, mode_out, total, received, errors, err_seen);
        if (errors == 0 && received == total && err_seen == 0) $display("RESULT: PASS");
        else $display("RESULT: FAIL");
        $finish;
    end
endmodule
