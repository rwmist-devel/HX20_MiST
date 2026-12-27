// The LCD in the middle of a 640x480 picture, and the counter of the tape below it. With the external
// display, the LCD is at the top at half the size, with the counter at its right.
// Each dot of 25 MHz has two halves, that draw the gaps between the dots of the LCD. For the HDMI, that
// has a clock for each dot, they are mixed.
//
// Macros: DUAL_TAPE has a counter for each of the two tapes. DECK has the photo of the computer, with the
// LCD in its place: 640x432 in block RAM (rom/deck.mif, made by tools/mkdeck.py), and the counters below it.

module video(
    input clk, // 50 MHz

    // dot of the LCD, the answer takes three clocks
    output [6:0] lcd_x,
    output [5:0] lcd_y,
    input lcd_on,

    // external display, that draws with the same counters
    input ext_on,
    output reg ce,
    output reg [9:0] hcnt,
    output reg [9:0] vcnt,
    input ext_area,
    input ext_dot,
    input ext_colour,
    input [2:0] ext_code,
    input [1:0] ext_gap0,
    input [1:0] ext_gap1,

    // the photo: 0 no, 1 all of it, 2 the part of the LCD at twice the size. Not with the external display
    input [1:0] deck,

    input tape_show,
    input tape_micro,
    input tape_motor,
    input tape_recording,
    input [15:0] tape_position,
    input [15:0] tape_length,
    // the second line, with DUAL_TAPE
    input tape2_show,
    input tape2_motor,
    input tape2_recording,
    input [15:0] tape2_position,
    input [15:0] tape2_length,

    output reg hs,
    output reg vs,
    output reg hb,
    output reg vb,
    output reg [7:0] r,
    output reg [7:0] g,
    output reg [7:0] b,

    // the same picture, a color for each dot
    output reg dot_hs,
    output reg dot_vs,
    output reg dot_hb,
    output reg dot_vb,
    output reg [7:0] dot_r,
    output reg [7:0] dot_g,
    output reg [7:0] dot_b
);

    // the counter has 14 characters of 12x14 dots
`ifdef DECK
    // the first dot of the LCD in the photo is at 191, 72 (tools/mkdeck.py). The part at twice the size
    // starts at 151, 0
    wire photo_on = ~ext_on & deck != 2'd0;
    wire photo_zoom = deck[1];
`else
    wire photo_on = 1'b0;
    wire photo_zoom = 1'b0;
`endif
    wire lcd_half = ext_on | photo_on & ~photo_zoom;
    wire [9:0] lcd_left = ext_on ? 10'd200 : lcd_half ? 10'd191 : 10'd80;
    wire [9:0] lcd_top = ext_on ? 10'd8 : lcd_half ? 10'd72 : photo_on ? 10'd144 : 10'd176;
    wire [9:0] text_left = ext_on ? 10'd460 : 10'd236;
    wire [9:0] text_top = ext_on ? 10'd32 : photo_on ? 10'd438 : 10'd336;

    initial begin
        ce = 1'b0;
        hcnt = 10'd0;
        vcnt = 10'd0;
    end

    always @(posedge clk) begin
        ce <= ~ce;
        if (ce) begin
            hcnt <= hcnt + 10'd1;
            if (hcnt == 10'd799) begin
                hcnt <= 10'd0;
                vcnt <= vcnt == 10'd524 ? 10'd0 : vcnt + 10'd1;
            end
        end
    end

    wire lcd_area;
    wire lcd_dot;
    wire [1:0] gap0;
    wire [1:0] gap1;
    wire [23:0] lcd_rgb;

    hx20_lcd_video hx20_lcd_video(
        .clk(clk),
        .ce_pix(ce),
        .hcnt(hcnt),
        .vcnt(vcnt),
        .half_size(lcd_half),
        .x0(lcd_left),
        .y0(lcd_top),
        .dot_area(),
        .dot_x(lcd_x),
        .dot_y(lcd_y),
        .dot_on(lcd_on),
        .area(lcd_area),
        .on(lcd_dot),
        .gap0(gap0),
        .gap1(gap1)
    );

    hx20_lcd_colour hx20_lcd_colour(
        .on(ext_area ? ext_dot : lcd_dot),
        .gap(ext_area ? (ce ? ext_gap1 : ext_gap0) : (ce ? gap1 : gap0)),
        .rgb(lcd_rgb)
    );

    // colours of the MC6847, the video chip of the display
    function [23:0] colour(input [2:0] code);
        case (code)
            3'd0: colour = 24'h07ff00; // green
            3'd1: colour = 24'hffff00; // yellow
            3'd2: colour = 24'h3b08ff; // blue
            3'd3: colour = 24'hcc003b; // red
            3'd4: colour = 24'hffffff; // white
            3'd5: colour = 24'h07e399; // cyan
            3'd6: colour = 24'hff1cff; // magenta
            3'd7: colour = 24'hff8100; // orange
        endcase
    endfunction

    // "C1 MM:SS/MM:SS"
    function [34:0] glyph(input [3:0] char);
        case (char)
            4'h0: glyph = 35'b01110_10001_10011_10101_11001_10001_01110;
            4'h1: glyph = 35'b00100_01100_00100_00100_00100_00100_01110;
            4'h2: glyph = 35'b01110_10001_00001_00010_00100_01000_11111;
            4'h3: glyph = 35'b11110_00001_00001_01110_00001_00001_11110;
            4'h4: glyph = 35'b00010_00110_01010_10010_11111_00010_00010;
            4'h5: glyph = 35'b11111_10000_10000_11110_00001_00001_11110;
            4'h6: glyph = 35'b01110_10000_10000_11110_10001_10001_01110;
            4'h7: glyph = 35'b11111_00001_00010_00100_01000_01000_01000;
            4'h8: glyph = 35'b01110_10001_10001_01110_10001_10001_01110;
            4'h9: glyph = 35'b01110_10001_10001_01111_00001_00001_01110;
            4'ha: glyph = 35'b01111_10000_10000_10000_10000_10000_01111; // C
            4'hb: glyph = 35'b00000_00100_00000_00000_00000_00100_00000; // :
            4'hc: glyph = 35'b00001_00010_00010_00100_01000_01000_10000; // /
            default: glyph = 35'd0;
        endcase
    endfunction

`ifdef DUAL_TAPE
    // CAS1, and CAS0 20 lines below
    wire second = vcnt >= text_top + 10'd18;
    wire line_show = second ? tape2_show : tape_show;
    wire line_micro = second;
    wire line_motor = second ? tape2_motor : tape_motor;
    wire line_recording = second ? tape2_recording : tape_recording;
    wire [15:0] line_position = second ? tape2_position : tape_position;
    wire [15:0] line_length = second ? tape2_length : tape_length;
    wire [9:0] text_y = vcnt - (second ? text_top + 10'd20 : text_top);
`else
    wire line_show = tape_show;
    wire line_micro = tape_micro;
    wire line_motor = tape_motor;
    wire line_recording = tape_recording;
    wire [15:0] line_position = tape_position;
    wire [15:0] line_length = tape_length;
    wire [9:0] text_y = vcnt - text_top;
`endif

    wire [55:0] text = {4'ha, 3'd0, ~line_micro, 4'hf, line_position[15:8], 4'hb, line_position[7:0], 4'hc,
        line_length[15:8], 4'hb, line_length[7:0]};
    reg [55:0] line;
    reg [3:0] left; // characters left in the line
    reg [2:0] column;
    reg half;
    reg [34:0] shape;
    reg text_dot;
    wire text_line = text_y < 10'd14;

    always @(posedge clk) begin
        if (ce) begin
            text_dot <= left != 4'd0 & column < 3'd5 & shape[6'd34 - {3'd0, column} - {3'd0, text_y[3:1]} * 6'd5];
            if (hcnt == text_left) begin
                line <= text;
                left <= line_show & text_line ? 4'd14 : 4'd0;
                column <= 3'd0;
                half <= 1'b0;
            end else if (left != 4'd0) begin
                half <= ~half;
                if (half) begin
                    column <= column + 3'd1;
                    if (column == 3'd5) begin
                        column <= 3'd0;
                        left <= left - 4'd1;
                        line <= {line[51:0], 4'hf};
                    end
                end
            end
        end
        shape <= glyph(line[55:52]);
    end

`ifdef DECK
    // ---- photo: four clocks, as the dot of the LCD
    (* ramstyle = "M9K" *) reg [17:0] palette[0:255];
    initial begin
        $readmemh("../../rom/deck_pal.hex", palette);
    end

    wire [9:0] photo_x = photo_zoom ? {1'b0, hcnt[9:1]} + 10'd151 : hcnt;
    wire [8:0] photo_y = photo_zoom ? {1'b0, vcnt[8:1]} : vcnt[8:0];
    reg [18:0] photo_at;
    wire [7:0] photo_code_2;
    reg [17:0] photo_color;
    reg photo_area_1;
    reg photo_area;

    always @(posedge clk) begin
        // outside of the photo the first one is read
        photo_at <= hcnt < 10'd640 & vcnt < 10'd432 ? {photo_y, 9'd0} + {photo_y, 7'd0} + photo_x : 19'd0;
        photo_color <= palette[photo_code_2];
        if (ce) begin
            photo_area_1 <= photo_on & vcnt < 10'd432;
            photo_area <= photo_area_1;
        end
    end

    // the dots of the LCD make its glass darker, as in hx20_lcd_colour
`ifdef VERILATOR
    reg [7:0] photo[0:276479];
    reg [7:0] photo_code;
    reg [7:0] photo_code_q;
    initial $readmemh("rom/deck.hex", photo);
    always @(posedge clk) begin
        photo_code <= photo[photo_at];
        photo_code_q <= photo_code;
    end
    assign photo_code_2 = photo_code_q;
`else
    // an explicit block: Quartus takes very long to load a file of this size with $readmemh
    altsyncram #(
        .operation_mode("ROM"),
        .width_a(8),
        .widthad_a(19),
        .numwords_a(276480),
        .outdata_reg_a("CLOCK0"),
        .init_file("../../rom/deck.mif"),
        .ram_block_type("M9K"),
        .lpm_type("altsyncram")
    ) photo (
        .clock0(clk),
        .address_a(photo_at),
        .q_a(photo_code_2)
    );
`endif

    wire [1:0] photo_gap = ce ? gap1 : gap0;
    wire [5:0] photo_light = ~lcd_dot ? 6'd32 : photo_gap[1] ? 6'd20 : photo_gap[0] ? 6'd15 : 6'd9;

    function [7:0] light(input [5:0] value, input [5:0] amount);
        reg [13:0] product;
        begin
            product = {value, value[5:4]} * amount;
            light = product[12:5];
        end
    endfunction
`endif

    // the dot of the LCD arrives two steps late, the same for all the signals
    reg [1:0] hs_d;
    reg [1:0] vs_d;
    reg [1:0] hb_d;
    reg [1:0] vb_d;

    always @(posedge clk) begin
        if (ce) begin
            hs_d <= {hs_d[0], ~(hcnt >= 10'd656 & hcnt < 10'd752)};
            vs_d <= {vs_d[0], ~(vcnt >= 10'd490 & vcnt < 10'd492)};
            hb_d <= {hb_d[0], hcnt >= 10'd640};
            vb_d <= {vb_d[0], vcnt >= 10'd480};
        end
        hs <= hs_d[1];
        vs <= vs_d[1];
        hb <= hb_d[1];
        vb <= vb_d[1];
        if (hb_d[1] | vb_d[1])
            {r, g, b} <= 24'd0;
`ifdef DECK
        else if (photo_area)
            {r, g, b} <= {light(photo_color[17:12], photo_light), light(photo_color[11:6], photo_light),
                light(photo_color[5:0], photo_light)};
`endif
        else if (ext_area & ext_colour)
            {r, g, b} <= colour(ext_code);
        else if (lcd_area & ~photo_on | ext_area)
            {r, g, b} <= lcd_rgb;
        else if (text_dot)
            {r, g, b} <= line_recording ? 24'he02020 : line_motor ? 24'h20e040 : 24'h8a8a85;
        else
            {r, g, b} <= 24'd0;
    end

    // while ce is high, r, g and b have the first half of a dot
    reg [7:0] first_r;
    reg [7:0] first_g;
    reg [7:0] first_b;

    function [7:0] middle(input [7:0] one, input [7:0] other);
        reg [8:0] sum;
        begin
            sum = one + other;
            middle = sum[8:1];
        end
    endfunction

    always @(posedge clk) begin
        if (ce) begin
            {first_r, first_g, first_b} <= {r, g, b};
        end else begin
            {dot_hs, dot_vs, dot_hb, dot_vb} <= {hs, vs, hb, vb};
            dot_r <= middle(first_r, r);
            dot_g <= middle(first_g, g);
            dot_b <= middle(first_b, b);
        end
    end

endmodule
