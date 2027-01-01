//============================================================================
//  Epson HX-20 for the MiST family of boards (MiST, SiDi, SiDi128, Poseidon).
//
//  From the Calypso core by Manuel Teira (teiram/calypso-ports, hx20).
//  Adapted to these boards by Shaeon (Carlos Palmero).
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//
//  This program is distributed in the hope that it will be useful, but WITHOUT
//  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//  FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for
//  more details.
//
//  You should have received a copy of the GNU General Public License along
//  with this program; if not, write to the Free Software Foundation, Inc.,
//  51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
//============================================================================
`default_nettype none

// The board is chosen with a macro in its .qsf: MIST, SIDI, SIDI128 or POSEIDON.
//   - MiST and SiDi: 27 MHz clock, 6-bit VGA, sigma-delta audio.
//   - SiDi128: 50 MHz, 8-bit VGA, I2S, HDMI.
//   - Poseidon: 50 MHz, 6-bit VGA, I2S.
// Other macros: DUAL_TAPE, DECK and NO_EXT_DISPLAY (rtl/machine.sv).
`ifdef MIST
`define CLOCK_IN_27
`endif
`ifdef SIDI
`define CLOCK_IN_27
`endif

module hx20_mist_top(
`ifdef CLOCK_IN_27
    input CLOCK_27,
`else
    input CLOCK_50,
`endif

    output LED,
    output [VGA_BITS-1:0] VGA_R,
    output [VGA_BITS-1:0] VGA_G,
    output [VGA_BITS-1:0] VGA_B,
    output VGA_HS,
    output VGA_VS,

    input SPI_SCK,
    inout SPI_DO,
    input SPI_DI,
    input SPI_SS2,
    input SPI_SS3,
    input CONF_DATA0,

`ifdef I2S_AUDIO
    output I2S_BCK,
    output I2S_LRCK,
    output I2S_DATA,
`endif
`ifdef USE_HDMI
    output HDMI_RST,
    output [7:0] HDMI_R,
    output [7:0] HDMI_G,
    output [7:0] HDMI_B,
    output HDMI_HS,
    output HDMI_VS,
    output HDMI_DE,
    output HDMI_PCLK,
    inout HDMI_SDA,
    inout HDMI_SCL,
    output HDMI_MCLK,
    output HDMI_BCK,
    output HDMI_LRCK,
    output HDMI_SDATA,
`endif
`ifdef DELTASIGMA_AUDIO
    output AUDIO_L,
    output AUDIO_R,
`endif

    output [12:0] SDRAM_A,
    inout [15:0] SDRAM_DQ,
    output SDRAM_DQML,
    output SDRAM_DQMH,
    output SDRAM_nWE,
    output SDRAM_nCAS,
    output SDRAM_nRAS,
    output SDRAM_nCS,
    output [1:0] SDRAM_BA,
    output SDRAM_CLK,
    output SDRAM_CKE
);



`ifdef VGA_8BIT
localparam VGA_BITS = 8;
`else
localparam VGA_BITS = 6;
`endif

`ifdef CLOCK_IN_27
wire clk_in = CLOCK_27;
`else
wire clk_in = CLOCK_50;
`endif


`ifdef BIG_OSD
localparam bit BIG_OSD = 1;
`define SEP "-;",
`else
localparam bit BIG_OSD = 0;
`define SEP
`endif

// SiDi128: HDMI through the IT6613, configured by the ARM (rtl/hdmi_sidi128.sv)
`ifdef USE_HDMI
localparam bit HDMI = 1;
`else
localparam bit HDMI = 0;
`endif

// The LED lights while a file loads, the tape runs or there is something to write to a disk
assign LED = ~(ioctl_download | tape_running | floppy_busy);

`include "build_id.v"
localparam CONF_STR = {
    "HX20;;",
    `SEP
`ifdef DUAL_TAPE
    "S1U,WAV,Load CAS1 Tape;",
    "S3U,WAVIMGDSK,Load CAS0 or Floppy B;",
`else
    "S1U,WAV,Load Tape;",
    "O2,Tape Unit,CAS1 External,CAS0 Internal;",
`endif
    "T3,Rewind Tape;",
    "T4,Tape Back 10 s;",
    "T5,Tape Forward 10 s;",
    "O7,Tape Audio,Off,On;",
    `SEP
    "S2U,IMGDSK,Floppy A;",
`ifndef DUAL_TAPE
    "S3U,IMGDSK,Floppy B;",
`endif
    "OC,TF-20 Floppy Unit,Off,On;",
    `SEP
    "S0U,VHDRAM,Battery RAM;",
`ifndef NO_EXT_DISPLAY
    "ODE,External Display,Off,32x16,80x24;",
`endif
`ifdef DECK
    "OFG,View,LCD,Computer,Computer 2x;",
`endif
    "O8,Memory,32 KB,16 KB + Option ROM;",
    "F1,ROMBIN,Load Option ROM;",
    "O9B,Country,USA,France,Germany,England,Denmark,Sweden,Italy,Spain;",
    `SEP
    "T0,Reset;",
    "V,v",`BUILD_DATE
};

/////////////////  CLOCKS  ////////////////////////

wire clk_sys; // 50 MHz
wire clk_hdmi; // 25 MHz, only for the HDMI of the SiDi128
wire pll_locked;

pll pll(
    .inclk0(clk_in),
    .c0(clk_sys),
`ifdef USE_HDMI
    .c1(clk_hdmi),
`endif
    .locked(pll_locked)
);

/////////////////  IO  ///////////////////////////

wire [31:0] status;
wire [1:0] buttons;

wire ioctl_download;
wire [7:0] ioctl_index;
wire ioctl_wr;
wire [24:0] ioctl_addr;
wire [7:0] ioctl_dout;
wire scandoubler_disable;
wire no_csync;
wire ypbpr;
wire [63:0] rtc;

wire key_pressed;
wire [7:0] key_code;
wire key_strobe;
wire key_extended;

wire [31:0] sd_lba;
wire [3:0] sd_rd;
wire [3:0] sd_wr;
wire sd_ack;
wire [8:0] sd_buff_addr;
wire [7:0] sd_buff_dout;
wire [7:0] sd_buff_din;
wire sd_buff_wr;
wire [3:0] img_mounted;
wire [63:0] img_size;

`ifdef USE_HDMI
wire i2c_start;
wire i2c_read;
wire [6:0] i2c_addr;
wire [7:0] i2c_subaddr;
wire [7:0] i2c_dout;
wire [7:0] i2c_din;
wire i2c_ack;
wire i2c_end;
`endif

user_io_sd #(
    .STRLEN($size(CONF_STR)>>3),
    .SD_IMAGES(4),
    .FEATURES(32'h0 | (BIG_OSD << 13) | (HDMI << 14)))
user_io(
`ifdef USE_HDMI
    .i2c_start(i2c_start),
    .i2c_read(i2c_read),
    .i2c_addr(i2c_addr),
    .i2c_subaddr(i2c_subaddr),
    .i2c_dout(i2c_dout),
    .i2c_din(i2c_din),
    .i2c_ack(i2c_ack),
    .i2c_end(i2c_end),
`endif
    .clk_sys(clk_sys),
    .clk_sd(clk_sys),
    .SPI_SS_IO(CONF_DATA0),
    .SPI_CLK(SPI_SCK),
    .SPI_MOSI(SPI_DI),
    .SPI_MISO(SPI_DO),

    .conf_str(CONF_STR),
    .status(status),
    .scandoubler_disable(scandoubler_disable),
    .ypbpr(ypbpr),
    .no_csync(no_csync),
    .buttons(buttons),
    .rtc(rtc),

    .sd_conf(1'b0),
    .sd_sdhc(1'b1),
    .sd_lba(sd_lba),
    .sd_rd(sd_rd),
    .sd_wr(sd_wr),
    .sd_ack(sd_ack),
    .sd_buff_addr(sd_buff_addr),
    .sd_dout(sd_buff_dout),
    .sd_din(sd_buff_din),
    .sd_dout_strobe(sd_buff_wr),

    .img_mounted(img_mounted),
    .img_size(img_size),

    .key_strobe(key_strobe),
    .key_code(key_code),
    .key_pressed(key_pressed),
    .key_extended(key_extended)
);

data_io data_io(
    .clk_sys(clk_sys),
    .SPI_SCK(SPI_SCK),
    .SPI_SS2(SPI_SS2),

    .SPI_SS4(1'b1),

    .SPI_DI(SPI_DI),
    .SPI_DO(SPI_DO),

    .clkref_n(1'b0),
    .ioctl_download(ioctl_download),
    .ioctl_index(ioctl_index),
    .ioctl_wr(ioctl_wr),
    .ioctl_addr(ioctl_addr),
    .ioctl_dout(ioctl_dout)
);

/////////////////  RESET  /////////////////////////

// SiDi128: the ARM configures the HDMI 1-2 s after loading the core
`ifdef USE_HDMI
wire hdmi_busy;
hdmi_wait #(32'd125_000_000) hdmi_wait(  // 2.5 s
    .clk(clk_sys),
    .locked(pll_locked),
    .busy(hdmi_busy)
);
`else
wire hdmi_busy = 1'b0;
`endif

wire reset = status[0] | buttons[1] | ~pll_locked | hdmi_busy;

///////////////////   CORE   ///////////////////

wire [7:0] red;
wire [7:0] green;
wire [7:0] blue;
wire hsync;
wire vsync;
wire hblank;
wire vblank;
wire dot_hs;
wire dot_vs;
wire dot_hb;
wire dot_vb;
wire [7:0] dot_r;
wire [7:0] dot_g;
wire [7:0] dot_b;
wire piezo;
wire tape_sound;
wire tape_running;
wire floppy_busy;

// The io controller does not send any key with the OSD open, not even that a key is released:
// all of them are released when it opens
wire osd_open;
reg [2:0] osd_open_r = 3'd0;
reg [10:0] ps2_key = 11'd0;

always @(posedge clk_sys) begin
    osd_open_r <= {osd_open_r[1:0], osd_open};
    if (key_strobe)
        ps2_key <= {~ps2_key[10], key_pressed, key_extended, key_code};
end

// SDRAM_CLK is clk_sys inverted, from the DDIO register of the pin: the chip
// takes commands and data half a cycle after they leave
altddio_out #(
    .extend_oe_disable("OFF"),
    .invert_output("OFF"),
    .lpm_hint("UNUSED"),
    .lpm_type("altddio_out"),
    .oe_reg("UNREGISTERED"),
    .power_up_high("OFF"),
    .width(1))
sdramclk_ddr(
    .datain_h(1'b0),
    .datain_l(1'b1),
    .outclock(clk_sys),
    .dataout(SDRAM_CLK),
    .aclr(1'b0),
    .aset(1'b0),
    .oe(1'b1),
    .outclocken(1'b1),
    .sclr(1'b0),
    .sset(1'b0)
);

machine machine(
    .clk(clk_sys),
    .init(~pll_locked),
    .reset(reset),

    .rom_download(ioctl_download & ioctl_index == 8'd0),
    .option_download(ioctl_download & ioctl_index[5:0] == 6'd1), // from the menu, or HX20.R01
    .ioctl_wr(ioctl_wr),
    .ioctl_addr(ioctl_addr),
    .ioctl_dout(ioctl_dout),

    .ps2_key(ps2_key),
    .release_keys(osd_open_r[1] & ~osd_open_r[2]),
    .country(status[11:9]),
    .expansion_ram(~status[8]),
    .tf20_on(status[12]),
    .ext_on(|status[14:13]),
    .ext_wide(status[14]),
    .deck(status[16:15]),
    .rtc(rtc),

    .tape_micro(status[2]),
    .tape_rewind(status[3]),
    .tape_back(status[4]),
    .tape_forward(status[5]),

    .img_mounted(img_mounted),
    .img_size(img_size),
    .sd_lba(sd_lba),
    .sd_rd(sd_rd),
    .sd_wr(sd_wr),
    .sd_ack(sd_ack),
    .sd_buff_addr(sd_buff_addr),
    .sd_buff_dout(sd_buff_dout),
    .sd_buff_din(sd_buff_din),
    .sd_buff_wr(sd_buff_wr),

    .hs(hsync),
    .vs(vsync),
    .hb(hblank),
    .vb(vblank),
    .r(red),
    .g(green),
    .b(blue),

    .dot_hs(dot_hs),
    .dot_vs(dot_vs),
    .dot_hb(dot_hb),
    .dot_vb(dot_vb),
    .dot_r(dot_r),
    .dot_g(dot_g),
    .dot_b(dot_b),

    .piezo(piezo),
    .tape_sound(tape_sound),
    .tape_running(tape_running),
    .floppy_busy(floppy_busy),

    .SDRAM_A(SDRAM_A),
    .SDRAM_DQ(SDRAM_DQ),
    .SDRAM_DQML(SDRAM_DQML),
    .SDRAM_DQMH(SDRAM_DQMH),
    .SDRAM_nCS(SDRAM_nCS),
    .SDRAM_nRAS(SDRAM_nRAS),
    .SDRAM_nCAS(SDRAM_nCAS),
    .SDRAM_nWE(SDRAM_nWE),
    .SDRAM_BA(SDRAM_BA),
    .SDRAM_CKE(SDRAM_CKE)
);

///////////////////   VIDEO   ///////////////////

mist_video #(
    .COLOR_DEPTH(8),
    .SD_HCNT_WIDTH(10),
    .USE_BLANKS(1'b1),
    .OSD_COLOR(3'b001),
    .OUT_COLOR_DEPTH(VGA_BITS),
    .BIG_OSD(BIG_OSD))
mist_video(
    .clk_sys(clk_sys),
    .SPI_SCK(SPI_SCK),
    .SPI_SS3(SPI_SS3),
    .SPI_DI(SPI_DI),

    .R(red),
    .G(green),
    .B(blue),
    .HBlank(hblank),
    .VBlank(vblank),
    .HSync(hsync),
    .VSync(vsync),

    .VGA_R(VGA_R),
    .VGA_G(VGA_G),
    .VGA_B(VGA_B),
    .VGA_VS(VGA_VS),
    .VGA_HS(VGA_HS),

    // the picture is already 640x480
    .ce_divider(3'd1),
    .scandoubler_disable(1'b1),
    .no_csync(no_csync | ~scandoubler_disable),
    .scanlines(2'd0),
    .ypbpr(ypbpr),
    .osd_enable(osd_open)
);

// HDMI: 640x480 (800 x 525 clocks of 25 MHz), the same picture as in the VGA output
`ifdef USE_HDMI
hdmi_sidi128 #(
    .COLOR_DEPTH(8),
    .SD_HCNT_WIDTH(10),
    .USE_BLANKS(1'b1),
    .OSD_COLOR(3'b001),
    .BIG_OSD(BIG_OSD),
    .IO_CLK_FREQ(50_000_000))
hdmi(
    .clk_io(clk_sys),
    .i2c_start(i2c_start),
    .i2c_read(i2c_read),
    .i2c_addr(i2c_addr),
    .i2c_subaddr(i2c_subaddr),
    .i2c_dout(i2c_dout),
    .i2c_din(i2c_din),
    .i2c_ack(i2c_ack),
    .i2c_end(i2c_end),

    .clk_vid(clk_hdmi),
    .SPI_SCK(SPI_SCK),
    .SPI_SS3(SPI_SS3),
    .SPI_DI(SPI_DI),
    .scanlines(2'd0),
    .ce_divider(3'd1),
    .scandoubler_disable(1'b1),
    .R(dot_r),
    .G(dot_g),
    .B(dot_b),
    .HBlank(dot_hb),
    .VBlank(dot_vb),
    .HSync(dot_hs),
    .VSync(dot_vs),

    .i2s_bck(I2S_BCK),
    .i2s_lrck(I2S_LRCK),
    .i2s_data(I2S_DATA),

    .HDMI_RST(HDMI_RST),
    .HDMI_R(HDMI_R),
    .HDMI_G(HDMI_G),
    .HDMI_B(HDMI_B),
    .HDMI_HS(HDMI_HS),
    .HDMI_VS(HDMI_VS),
    .HDMI_DE(HDMI_DE),
    .HDMI_PCLK(HDMI_PCLK),
    .HDMI_SDA(HDMI_SDA),
    .HDMI_SCL(HDMI_SCL),
    .HDMI_MCLK(HDMI_MCLK),
    .HDMI_BCK(HDMI_BCK),
    .HDMI_LRCK(HDMI_LRCK),
    .HDMI_SDATA(HDMI_SDATA)
);
`endif

///////////////////   AUDIO   ///////////////////

// The piezo goes up and down around zero, and to zero after 2 ms of silence
reg [16:0] silence = 17'd0;
reg [15:0] piezo_audio = 16'd0;
wire [15:0] audio = piezo_audio + {4'd0, status[7] & tape_sound, 11'd0};

always @(posedge clk_sys) begin
    if (piezo) begin
        silence <= 17'd0;
        piezo_audio <= 16'h1800;
    end else if (silence != 17'd100000) begin
        silence <= silence + 17'd1;
        piezo_audio <= 16'he800;
    end else begin
        piezo_audio <= 16'd0;
    end
end

`ifdef I2S_AUDIO
i2s i2s(
    .reset(1'b0),
    .clk(clk_sys),
    .clk_rate(32'd50_000_000),

    .sclk(I2S_BCK),
    .lrclk(I2S_LRCK),
    .sdata(I2S_DATA),

    .left_chan(audio),
    .right_chan(audio)
);
`endif

`ifdef DELTASIGMA_AUDIO
dac #(.C_bits(16)) dac_l(
    .clk_i(clk_sys),
    .res_n_i(1'b1),
    .dac_i({~audio[15], audio[14:0]}),
    .dac_o(AUDIO_L)
);
assign AUDIO_R = AUDIO_L;
`endif

endmodule
