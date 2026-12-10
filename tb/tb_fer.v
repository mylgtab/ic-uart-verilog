`timescale 1ns/1ps
// Frame-error comparison over a glitch channel: 1x, 16x and adaptive receivers.
// Glitches are one-clock inversions with probability GLITCH_PERMILLE/1000 per clock.
module tb_fer;
    parameter integer GLITCH_PERMILLE = 5;
    parameter integer FRAMES = 100;
    localparam integer CPB = 64;
    localparam integer FRAME_CLKS = 12 * CPB;

    reg clk = 0, rst_n = 0, tx_start = 0;
    reg [7:0] tx_data = 0;
    wire tx_raw, tx_noisy, tx_busy;

    uart_tx #(.CLKS_PER_BIT(CPB), .PARITY(0)) u_tx (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start), .tx_data(tx_data),
        .tx(tx_raw), .tx_busy(tx_busy)
    );

    reg glitch = 0;
    integer rng = 13;
    always @(posedge clk) glitch <= ($unsigned($random(rng)) % 1000) < GLITCH_PERMILLE;
    assign tx_noisy = glitch ? ~tx_raw : tx_raw;

    wire [7:0] d1, d16, dA;
    wire v1, v16, vA, e1, e16, eA;
    wire [1:0] modeA;

    uart_rx #(.CLKS_PER_BIT(CPB), .PARITY(0)) r1 (
        .clk(clk), .rst_n(rst_n), .rx(tx_noisy), .rx_data(d1), .rx_valid(v1), .rx_err(e1));
    uart_rx_os #(.CLKS_PER_BIT(CPB), .PARITY(0)) r16 (
        .clk(clk), .rst_n(rst_n), .rx(tx_noisy), .rx_data(d16), .rx_valid(v16), .rx_err(e16));
    uart_rx_adapt #(.CLKS_PER_BIT(CPB), .PARITY(0)) rA (
        .clk(clk), .rst_n(rst_n), .rx(tx_noisy), .rx_data(dA), .rx_valid(vA), .rx_err(eA), .mode_out(modeA));

    always #5 clk = ~clk;

    reg [7:0] mem [0:FRAMES-1];
    integer wr = 0, rd1 = 0, rd16 = 0, rdA = 0;
    integer got1 = 0, got16 = 0, gotA = 0;
    integer bad1 = 0, bad16 = 0, badA = 0;
    integer c1 = 0, c4 = 0, c16 = 0;

    always @(posedge clk) begin
        if (v1) begin
            got1 = got1 + 1;
            if (!e1 && rd1 < wr && d1 !== mem[rd1]) bad1 = bad1 + 1;
            rd1 = rd1 + 1;
        end
        if (v16) begin
            got16 = got16 + 1;
            if (!e16 && rd16 < wr && d16 !== mem[rd16]) bad16 = bad16 + 1;
            rd16 = rd16 + 1;
        end
        if (vA) begin
            gotA = gotA + 1;
            if (!eA && rdA < wr && dA !== mem[rdA]) badA = badA + 1;
            rdA = rdA + 1;
            if (modeA == 2'd0) c1 = c1 + 1;
            else if (modeA == 2'd1) c4 = c4 + 1;
            else c16 = c16 + 1;
        end
    end

    integer seed = 32'h5EED_2026;
    integer i;
    initial begin
        for (i = 0; i < FRAMES; i = i + 1) mem[i] = $random(seed);
        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);
        for (i = 0; i < FRAMES; i = i + 1) begin
            tx_data = mem[i];
            wr = i + 1;
            tx_start = 1;
            @(posedge clk);
            tx_start = 0;
            repeat (FRAME_CLKS) @(posedge clk);
        end
        repeat (3 * FRAME_CLKS) @(posedge clk);
        $display("RESULT p=%0d/1000 frames=%0d | 1x got=%0d bad=%0d | 16x got=%0d bad=%0d | adaptive got=%0d bad=%0d modes=%0d/%0d/%0d",
                 GLITCH_PERMILLE, FRAMES, got1, bad1, got16, bad16, gotA, badA, c1, c4, c16);
        $finish;
    end
endmodule
