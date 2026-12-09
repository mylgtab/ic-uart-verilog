// UART transmitter: 8N1 with optional parity
// PARITY: 0 = none, 1 = even, 2 = odd
module uart_tx #(
    parameter integer CLKS_PER_BIT = 434,
    parameter integer PARITY       = 0
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output reg        tx,
    output reg        tx_busy
);
    localparam IDLE=3'd0, START=3'd1, DATA=3'd2, PAR=3'd3, STOP=3'd4;
    reg [2:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shift;
    reg        par_bit;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; clk_cnt <= 0; bit_idx <= 0; shift <= 0;
            tx <= 1'b1; tx_busy <= 1'b0; par_bit <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    tx <= 1'b1; clk_cnt <= 0; bit_idx <= 0; tx_busy <= 1'b0;
                    if (tx_start) begin
                        shift   <= tx_data;
                        par_bit <= (PARITY == 1) ? ^tx_data :
                                   (PARITY == 2) ? ~^tx_data : 1'b0;
                        state   <= START; tx_busy <= 1'b1;
                    end
                end
                START: begin
                    tx <= 1'b0;
                    if (clk_cnt == CLKS_PER_BIT-1) begin clk_cnt <= 0; state <= DATA; end
                    else clk_cnt <= clk_cnt + 1;
                end
                DATA: begin
                    tx <= shift[bit_idx];
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 0;
                        if (bit_idx == 3'd7) state <= (PARITY == 0) ? STOP : PAR;
                        else bit_idx <= bit_idx + 1;
                    end else clk_cnt <= clk_cnt + 1;
                end
                PAR: begin
                    tx <= par_bit;
                    if (clk_cnt == CLKS_PER_BIT-1) begin clk_cnt <= 0; state <= STOP; end
                    else clk_cnt <= clk_cnt + 1;
                end
                STOP: begin
                    tx <= 1'b1;
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 0; state <= IDLE; tx_busy <= 1'b0;
                    end else clk_cnt <= clk_cnt + 1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
