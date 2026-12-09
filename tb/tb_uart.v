`timescale 1ns/1ps
// Self-checking loopback test: send 4 bytes, expect the same bytes back.
module tb_uart;
    localparam integer CPB = 16;          // small divider keeps sim fast
    reg clk = 0, rst_n = 0, tx_start = 0;
    reg [7:0] tx_data = 0;
    wire tx_line;
    wire [7:0] rx_data;
    wire rx_valid;

    uart_top #(.CLKS_PER_BIT(CPB)) dut (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start), .tx_data(tx_data),
        .tx_line(tx_line), .rx_data(rx_data), .rx_valid(rx_valid)
    );

    always #5 clk = ~clk;                 // 100 MHz

    integer errors = 0, received = 0;
    reg [7:0] expected [0:3];
    initial begin
        expected[0] = 8'h55; expected[1] = 8'hA3;
        expected[2] = 8'h00; expected[3] = 8'hFF;
    end

    // Monitor
    always @(posedge clk) begin
        if (rx_valid) begin
            if (rx_data !== expected[received]) begin
                $display("FAIL: byte %0d expected %02h got %02h", received, expected[received], rx_data);
                errors = errors + 1;
            end else begin
                $display("PASS: byte %0d = %02h", received, rx_data);
            end
            received = received + 1;
        end
    end

    // Stimulus
    integer i;
    initial begin
        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);
        for (i = 0; i < 4; i = i + 1) begin
            tx_data = expected[i];
            tx_start = 1;
            @(posedge clk);
            tx_start = 0;
            wait (dut.tx_busy == 1'b0);
            repeat (2*CPB) @(posedge clk);
        end
        repeat (20*CPB) @(posedge clk);
        $display("---------------------------------------");
        $display("received=%0d errors=%0d", received, errors);
        if (errors == 0 && received == 4) $display("RESULT: PASS");
        else                              $display("RESULT: FAIL");
        $finish;
    end
endmodule
