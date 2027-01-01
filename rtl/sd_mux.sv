// The four images share the interface of the SD card: 0 battery RAM, 1 tape, 2 and 3 the drives of
// the TF-20, or 3 the tape of the microcassette. The tapes go first, as they can not wait.

module sd_mux(
    input clk,
    input tape3, // the image 3 is a tape
    input [3:0] mounted,

    input [31:0] lba [0:3],
    input [3:0] rd,
    input [3:0] wr,
    input [7:0] din [0:3],
    output [3:0] ack,

    output [31:0] sd_lba,
    output [3:0] sd_rd,
    output [3:0] sd_wr,
    output [7:0] sd_din,
    input sd_ack
);

    reg busy;
    reg kept; // taken back (a reset): the ARM may have read it, so it stays until it ends, as a read
    reg acked;
    reg [3:0] stale; // it asked to write before its image changed: it gets its answer, but of a read
    reg [3:0] mounted_1, mounted_2;
    reg [1:0] turn;
    wire [3:0] ask = rd | wr;
    wire [3:0] grant = busy ? 4'd1 << turn : 4'd0;

    wire [3:0] old = stale | mounted | mounted_1 | mounted_2;

    initial begin
        busy = 1'b0;
        kept = 1'b0;
        acked = 1'b0;
        turn = 2'd0;
        {stale, mounted_1, mounted_2} = 12'd0;
    end

    always @(posedge clk) begin
        mounted_1 <= mounted;
        mounted_2 <= mounted_1;
        stale <= old & wr & ~ack;
        if (~busy) begin
            kept <= 1'b0;
            acked <= 1'b0;
            if (~sd_ack & |ask) begin
                busy <= 1'b1;
                turn <= ask[1] ? 2'd1 : tape3 & ask[3] ? 2'd3 : ask[2] ? 2'd2 : ask[3] ? 2'd3 : 2'd0;
            end
        end else begin
            if (sd_ack)
                acked <= 1'b1;
            else if (acked & (kept | ~ask[turn]))
                busy <= 1'b0;
            if (~sd_ack & ~acked & ~ask[turn])
                kept <= 1'b1;
        end
    end

    assign sd_lba = lba[turn];
    assign sd_din = din[turn];
    wire back = kept | ~ask[turn];
    assign sd_rd = back ? (acked ? 4'd0 : grant) : (rd | (wr & old)) & grant;
    assign sd_wr = back ? 4'd0 : wr & ~old & grant;
    assign ack = sd_ack & ~kept ? grant : 4'd0;

endmodule
