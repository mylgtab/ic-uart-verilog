`timescale 1ns/1ps
// Deterministic noisy-start test for uart_rx_adapt.
// The start bit is driven with three sample points corrupted high, so the
// minority fraction is 3/16 -> the receiver must pick the 4x mode, then the
// payload must still be received correctly.
module tb_uart_noise;
    parameter integer PARITY = 0;
    localparam integer CPB = 64;
    reg clk = 0, rst_n = 0;
    reg rx = 1;
    wire [7:0] rx_data;
    wire rx_valid, rx_err;
    wire [1:0] mode_out;

    uart_rx_adapt #(.CLKS_PER_BIT(CPB), .PARITY(PARITY)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx(rx),
        .rx_data(rx_data), .rx_valid(rx_valid), .rx_err(rx_err), .mode_out(mode_out)
    );

    always #5 clk = ~clk;

    task hold_bit(input integer value, input integer cycles);
        integer k;
        begin
            rx = value;
            for (k = 0; k < cycles; k = k + 1) @(posedge clk);
        end
    endtask

    integer got = 0;
    reg [7:0] captured = 0;
    reg [1:0] captured_mode = 0;
    integer err_flag = 0;

    always @(posedge clk) begin
        if (rx_valid) begin
            got = got + 1;
            captured = rx_data;
            captured_mode = mode_out;
            err_flag = err_flag | rx_err;
        end
    end

    integer i;
    reg [7:0] payload = 8'hA5;
    initial begin
        repeat (10) @(posedge clk);
        rst_n = 1;
        repeat (10) @(posedge clk);
        // start bit with 3 high samples inside the 16-sample window:
        // low 8 cycles, high 12 cycles (samples at 12,16,20 land on 1), low 44
        hold_bit(0, 8); hold_bit(1, 12); hold_bit(0, 44);
        // 8 data bits, LSB first
        for (i = 0; i < 8; i = i + 1) hold_bit(payload[i], CPB);
        // optional parity bit: even parity of 0xA5 (four ones) is 0, odd is 1
        if (PARITY == 1) hold_bit(0, CPB);
        else if (PARITY == 2) hold_bit(1, CPB);
        // stop bit
        hold_bit(1, CPB);
        repeat (4*CPB) @(posedge clk);
        $display("---------------------------------------");
        $display("noisy-start: got=%0d data=%02h mode=%0d err=%0d", got, captured, captured_mode, err_flag);
        if (got == 1 && captured == payload && captured_mode != 2'd0 && !err_flag)
            $display("RESULT: PASS (oversampling raised to mode=%0d, payload intact)", captured_mode);
        else
            $display("RESULT: FAIL");
        $finish;
    end
endmodule
