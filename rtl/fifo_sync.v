// Simple synchronous FIFO, single clock, combinational read
module fifo_sync #(
    parameter integer DATA_W = 8,
    parameter integer DEPTH  = 16
)(
    input  wire              clk,
    input  wire              rst_n,
    input  wire              wr_en,
    input  wire [DATA_W-1:0] wr_data,
    input  wire              rd_en,
    output wire [DATA_W-1:0] rd_data,
    output wire              full,
    output wire              empty,
    output reg  [$clog2(DEPTH):0] count
);
    localparam integer AW = $clog2(DEPTH);
    reg [DATA_W-1:0] mem [0:DEPTH-1];
    reg [AW-1:0] wr_ptr, rd_ptr;

    assign full  = (count == DEPTH);
    assign empty = (count == 0);
    assign rd_data = mem[rd_ptr];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= 0; rd_ptr <= 0; count <= 0;
        end else begin
            if (wr_en && !full) begin
                mem[wr_ptr] <= wr_data;
                wr_ptr <= wr_ptr + 1'b1;
            end
            if (rd_en && !empty) rd_ptr <= rd_ptr + 1'b1;
            if (wr_en && !full && !(rd_en && !empty))      count <= count + 1'b1;
            else if (!(wr_en && !full) && (rd_en && !empty)) count <= count - 1'b1;
        end
    end
endmodule
