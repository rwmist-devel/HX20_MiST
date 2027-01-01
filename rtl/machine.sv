// The HX-20: the two CPUs, their memory and devices, the tape, the battery RAM and the picture.
//
// Macros: NO_EXT_DISPLAY is without the external display. DUAL_TAPE has two tape players, the external
// cassette in the image 1 and the microcassette in the image 3, that is also the drive B of the TF-20.
// DECK, see video.sv.
//
// cpu_ce is 4 times the E clock of the CPUs (614.4 kHz). Each CPU has its bus ready some clocks
// after e_ce, and takes the data in the next one. The bus is stored in the first cpu_ce of the
// cycle, the devices are written after the second one (e_bus_ce) and the data for the CPU is
// stored in the third one, so there are 20 clocks at least for each of these paths.

module machine #(
    parameter CE_INC = 32'h0c9539b9 // 2.4576 MHz from 50 MHz
) (
    input clk, // 50 MHz
    input init,
    input reset,

    // ROM: 32 KB of the master CPU, 4 KB of the slave CPU and 2 KB of the TF-20
    input rom_download,
    // option ROM, 8 KB
    input option_download,
    input ioctl_wr,
    input [24:0] ioctl_addr,
    input [7:0] ioctl_dout,

    input [10:0] ps2_key,
    input release_keys, // the OSD opens
    input [2:0] country,
    input expansion_ram,
    input tf20_on,
    input ext_on,
    input ext_wide,
    input [1:0] deck,
    input [63:0] rtc,

    input tape_micro, // without DUAL_TAPE, the drive where the tape is
    input tape_rewind,
    input tape_back,
    input tape_forward,

    input [3:0] img_mounted,
    input [63:0] img_size,
    output [31:0] sd_lba,
    output [3:0] sd_rd,
    output [3:0] sd_wr,
    input sd_ack,
    input [8:0] sd_buff_addr,
    input [7:0] sd_buff_dout,
    output [7:0] sd_buff_din,
    input sd_buff_wr,

    output hs,
    output vs,
    output hb,
    output vb,
    output [7:0] r,
    output [7:0] g,
    output [7:0] b,

    // for the HDMI, with a clock for each dot
    output dot_hs,
    output dot_vs,
    output dot_hb,
    output dot_vb,
    output [7:0] dot_r,
    output [7:0] dot_g,
    output [7:0] dot_b,

    output piezo,
    output tape_sound,
    output tape_running,
    output floppy_busy,

    output [12:0] SDRAM_A,
    inout [15:0] SDRAM_DQ,
    output SDRAM_DQML,
    output SDRAM_DQMH,
    output SDRAM_nCS,
    output SDRAM_nRAS,
    output SDRAM_nCAS,
    output SDRAM_nWE,
    output [1:0] SDRAM_BA,
    output SDRAM_CKE
);

    // The CPUs wait for the ROM. The RAM is cleared after it, as with an empty battery: the
    // SDRAM starts with random data.
    reg rom_loaded;
    reg old_download;
    reg clearing;
    reg clear_wr;
    reg [14:0] clear_addr;
    wire aux_done;

    initial begin
        rom_loaded = 1'b0;
        old_download = 1'b0;
        clearing = 1'b0;
        clear_wr = 1'b0;
        clear_addr = 15'd0;
    end

    always @(posedge clk) begin
        old_download <= rom_download;
        clear_wr <= 1'b0;
        if (old_download & ~rom_download & ~rom_loaded) begin
            clearing <= 1'b1;
            clear_wr <= 1'b1;
        end else if (clearing & aux_done) begin
            clear_addr <= clear_addr + 15'd1;
            clear_wr <= ~&clear_addr;
            clearing <= ~&clear_addr;
            rom_loaded <= &clear_addr;
        end
    end

    // The option ROM is in its socket since its file is loaded. After a file of less than 8 KB the
    // rest is filled with $FF, one byte every 64 clocks.
    reg option_loaded = 1'b0;
    reg old_option = 1'b0;
    reg [13:0] option_next = 14'd0; // the first address without data
    reg [5:0] fill_count = 6'd0;
    wire option_wr = option_download & ioctl_wr & ioctl_addr[24:13] == 12'd0;
    wire option_filling = option_loaded & ~option_download & ~option_next[13];
    wire fill_wr = option_filling & fill_count == 6'd1;

    always @(posedge clk) begin
        old_option <= option_download;
        fill_count <= option_filling ? fill_count + 6'd1 : 6'd0;
        if (option_download & ~old_option)
            option_next <= 14'd0;
        else if (option_wr)
            option_next <= {1'b0, ioctl_addr[12:0]} + 14'd1;
        else if (&fill_count)
            option_next <= option_next + 14'd1;
        if (option_wr)
            option_loaded <= 1'b1;
    end

    wire backup_hold;
    wire hold = ~rom_loaded | rom_download | option_download | option_filling | backup_hold;
    reg [2:0] cpu_reset_sync;
    reg [2:0] bus_reset_sync;
    wire cpu_reset = cpu_reset_sync[0];
    wire bus_reset = bus_reset_sync[0];

    initial begin
        cpu_reset_sync = 3'b111;
        bus_reset_sync = 3'b111;
    end

    always @(posedge clk) begin
        cpu_reset_sync <= reset | hold ? 3'b111 : {1'b0, cpu_reset_sync[2:1]};
        bus_reset_sync <= reset ? 3'b111 : {1'b0, bus_reset_sync[2:1]};
    end

    reg [31:0] ce_sum;
    reg [1:0] ce_phase;
    reg cpu_bus_ce;
    reg e_bus_ce;
    reg t2_bus_ce;
    wire [32:0] ce_next = {1'b0, ce_sum} + {1'b0, CE_INC};
    wire cpu_ce = ce_next[32];
    wire e_ce = cpu_ce & ce_phase == 2'd3;

    always @(posedge clk) begin
        if (reset | hold) begin
            ce_sum <= 32'd0;
            ce_phase <= 2'd0;
            cpu_bus_ce <= 1'b0;
            e_bus_ce <= 1'b0;
            t2_bus_ce <= 1'b0;
        end else begin
            ce_sum <= ce_next[31:0];
            ce_phase <= ce_phase + {1'b0, cpu_ce};
            cpu_bus_ce <= cpu_ce;
            e_bus_ce <= cpu_ce & ce_phase == 2'd1;
            t2_bus_ce <= cpu_ce & ce_phase[0];
        end
    end

    ///////////////////   CPUS   ///////////////////

    wire [15:0] cpu0_addr;
    wire [7:0] cpu0_dout;
    wire cpu0_rw;
    wire [15:0] cpu1_addr;
    wire [7:0] cpu1_dout;
    wire cpu1_rw;
    reg [7:0] cpu0_din;
    reg [7:0] cpu1_din;
    reg cpu0_irq;
    wire txd0;
    wire txd1;
    wire tout0;
    wire tout0_strobe;
    wire tout1;
    wire tout1_strobe;
    wire sci_route;
    wire micro_level;
    wire fd_txd;
    wire ext_txd;

    // the master talks to the slave, or to the TF-20 and the display in the high-speed serial connector
    hd6301 cpu0(
        .clk(clk),
        .bus_ce(e_bus_ce),
        .e_ce(e_ce),
        .reset(cpu_reset),
        .addr(cpu0_addr),
        .data_out(cpu0_dout),
        .data_in(cpu0_din),
        .rw(cpu0_rw),
        .rxd(sci_route ? txd1 : fd_txd & ext_txd),
        .txd(txd0),
        .icp(1'b0),
        .tout(tout0),
        .tout_strobe(tout0_strobe),
        .irq(cpu0_irq),
        .nmi(1'b0),
        .frc_dbg(),
        .pc_dbg(),
        .state_dbg(),
        .ccr_dbg(),
        .sp_dbg(),
        .a_dbg(),
        .b_dbg(),
        .x_dbg(),
        .sleep()
    );

    hd6301 #(
        .ENABLE_EXT_IRQ(1'b0))
    cpu1(
        .clk(clk),
        .bus_ce(e_bus_ce),
        .e_ce(e_ce),
        .reset(cpu_reset),
        .addr(cpu1_addr),
        .data_out(cpu1_dout),
        .data_in(cpu1_din),
        .rw(cpu1_rw),
        .rxd(sci_route ? txd0 : 1'b1),
        .txd(txd1),
        .icp(~micro_level),
        .tout(tout1),
        .tout_strobe(tout1_strobe),
        .irq(1'b0),
        .nmi(1'b0),
        .frc_dbg(),
        .pc_dbg(),
        .state_dbg(),
        .ccr_dbg(),
        .sp_dbg(),
        .a_dbg(),
        .b_dbg(),
        .x_dbg(),
        .sleep()
    );

    reg [15:0] addr0;
    reg [7:0] dout0;
    reg rw0;
    reg [15:0] addr1;
    reg [7:0] dout1;
    reg rw1;
    reg bus_start;
    wire [7:0] din0;
    wire [7:0] din1;
    wire irq_key;

    always @(posedge clk) begin
        bus_start <= 1'b0;
        if (cpu_reset) begin
            rw0 <= 1'b1;
            rw1 <= 1'b1;
        end else if (cpu_ce & ce_phase == 2'd0) begin
            addr0 <= cpu0_addr;
            dout0 <= cpu0_dout;
            rw0 <= cpu0_rw;
            addr1 <= cpu1_addr;
            dout1 <= cpu1_dout;
            rw1 <= cpu1_rw;
            bus_start <= 1'b1;
        end
        if (cpu_ce & ce_phase == 2'd2) begin
            cpu0_din <= din0;
            cpu1_din <= din1;
            cpu0_irq <= irq_key;
        end
    end

    ///////////////////   MEMORY AND DEVICES   ///////////////////

    wire [79:0] keys;
    wire [79:0] key_matrix;
    wire fd_on;
    wire [7:0] ksc;
    wire ext_sel;
    wire ext_ram;
    wire ext_opt;
    wire [7:0] ext_dout;
    wire [14:0] bk_addr;
    wire bk_we;
    wire bk_rd;
    wire [7:0] bk_wdata;
    wire [7:0] bk_regs;
    wire [7:0] aux_dout;
    wire external_motor;
    wire external_step;
    wire external_out;
    wire external_out_en;
    wire tape_mounted;
    wire tape_inserted;
    wire tape_level;
    wire [16:0] tape_rate;
`ifdef DUAL_TAPE
    wire micro_mounted;
    wire micro_inserted;
    wire micro_tape_level;
    wire [16:0] micro_rate;
    wire micro = micro_mounted;
    wire external_inserted = tape_inserted;
`else
    wire micro_tape_level = tape_level;
    wire micro = tape_micro & tape_mounted;
    wire external_inserted = ~tape_micro & tape_inserted;
`endif
    wire micro_p40;
    wire micro_p46;
    wire micro_count;
    wire [15:0] slave_cycles;
    wire [7:0] slave_p4;
    wire slave_p21;
    wire [6:0] lcd_x;
    wire [5:0] lcd_y;
    wire lcd_on;

    // The first three DIP switches are the country, all of them on in the USA. The fourth one is
    // on with a TF-20.
    assign key_matrix = {keys[79:40], fd_on, keys[38:30], ~country[2], keys[28:20], ~country[1], keys[18:10],
        ~country[0], keys[8:0]};
    assign micro_level = ~micro | micro_tape_level;

    // Sunday is 0 in the io controller, and 1 in the clock of the HX-20
    wire [7:0] week_day = rtc[55:48] + 8'd1;

    hx20_memory_shared mem(
        .clk(clk),
        .cpu_ce(cpu_ce),
        .cpu_bus_ce(cpu_bus_ce),
        .e_bus_ce(e_bus_ce),
        .t2_bus_ce(t2_bus_ce),
        .reset(bus_reset),

        .addr0(addr0),
        .data_in0(dout0),
        .data_out0(din0),
        .rw0(rw0),
        .addr1(addr1),
        .data_in1(dout1),
        .data_out1(din1),
        .rw1(rw1),
        .irq_key(irq_key),
        .sci_route(sci_route),
        .tout0(tout0),
        .tout0_strobe(tout0_strobe),
        .tout1(tout1),
        .tout1_strobe(tout1_strobe),
        .host_key_matrix(key_matrix),
        .host_keyboard_enable(1'b1),
        .host_rtc({9'd0, week_day, rtc[47:0]}),

        .exp_ram(expansion_ram),
        .opt_rom(option_loaded),
        .bk_addr(bk_addr),
        .bk_we(bk_we),
        .bk_wdata(bk_wdata),
        .bk_rdata(bk_regs),
        .secrom_wr(rom_download & ioctl_wr & ioctl_addr[24:12] == 13'd8),
        .secrom_waddr(ioctl_addr[11:0]),
        .secrom_din(ioctl_dout),
        .ext_sel(ext_sel),
        .ext_ram(ext_ram),
        .ext_opt(ext_opt),
        .ext_dout(ext_dout),

        .tape_mounted(tape_mounted),
        .tape_inserted(external_inserted),
        .tape_level(tape_level),
        .tape_rate(tape_rate),
        .tape_step(external_step),
        .tape_motor(external_motor),
        .tape_out(external_out),
        .tape_out_en(external_out_en),
        .cas0_active(micro),
        .cas0_p20(~micro_level),
        .cas0_p40(micro_p40),
        .cas0_p46(micro_p46),
        .cas0_mi1(micro_count),
        .slave_cycles(slave_cycles),
        .slave_p4(slave_p4),
        .slave_p21(slave_p21),

        .lcd_pix_x(lcd_x),
        .lcd_pix_y(lcd_y),
        .lcd_pix_on(lcd_on),
        .dbg_ksc_out(ksc),
        .dbg_piezo_out(piezo)
    );

    wire rom_wr = rom_download & ioctl_wr & ioctl_addr[24:15] == 10'd0;

    wire fd_rd;
    wire fd_wr;
    wire [15:0] fd_addr;
    wire [7:0] fd_din;
    wire [7:0] fd_dout;
    wire fd_done;

    memory memory(
        .clk(clk),
        .init(init),

        .cpu_rd(bus_start & rw0 & ext_sel),
        .cpu_wr(bus_start & ~rw0 & ext_sel & ext_ram),
        .cpu_addr(addr0),
        .cpu_option(ext_opt),
        .cpu_din(dout0),
        .cpu_dout(ext_dout),

        .fd_rd(fd_rd),
        .fd_wr(fd_wr),
        .fd_addr(fd_addr),
        .fd_din(fd_din),
        .fd_dout(fd_dout),
        .fd_done(fd_done),

        .option_wr(option_wr | fill_wr),
        .option_addr(option_download ? ioctl_addr[12:0] : option_next[12:0]),
        .option_din(option_download ? ioctl_dout : 8'hff),

        .aux_rd(bk_rd),
        .aux_wr(rom_wr | clear_wr | bk_we),
        .aux_addr(rom_download ? {1'b1, ioctl_addr[14:0]} : clearing ? {1'b0, clear_addr} : {1'b0, bk_addr}),
        .aux_din(rom_download ? ioctl_dout : clearing ? 8'd0 : bk_wdata),
        .aux_dout(aux_dout),
        .aux_done(aux_done),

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

    ///////////////////   KEYBOARD   ///////////////////

    // The ROM scans the columns from $FE, and writes $00 after a scan
    reg [7:0] old_ksc;
    wire [10:0] paced_key;

    always @(posedge clk)
        old_ksc <= ksc;

    hx20_key_pacer hx20_key_pacer(
        .clk(clk),
        .reset(reset | release_keys),
        .scan_done(old_ksc == 8'hfe & ksc == 8'h00),
        .scan_start(old_ksc == 8'h00 & ksc == 8'hfe),
        .ps2_key_in(ps2_key),
        .ps2_key_out(paced_key)
    );

    keyboard keyboard(
        .clk(clk),
        .reset(reset | release_keys),
        .ps2_key(paced_key),
        .matrix(keys)
    );

    ///////////////////   TAPE AND BATTERY RAM   ///////////////////

    wire micro_step;
    wire micro_motor;
    wire micro_rec;
    wire micro_back;
    wire micro_forward;
    wire at_start; // of the microcassette
    wire at_end;
    wire tape_recording;
    wire [15:0] tape_position;
    wire [15:0] tape_length;

    wire [31:0] tape_lba;
    wire tape_rd;
    wire tape_wr;
    wire tape_ack;
    wire [7:0] tape_din;
    wire [31:0] bk_lba;
    wire bk_sd_rd;
    wire bk_sd_wr;
    wire bk_ack;
    wire [7:0] bk_din;

    // The image 3 is a disk or a tape, by its size
    wire [63:0] disk3_size;
    wire tape3;
    wire [31:0] lba3;
    wire rd3;
    wire wr3;
    wire [7:0] din3;

`ifdef DUAL_TAPE
    wire [15:0] micro_position;
    wire [15:0] micro_length;
    wire micro_recording;
    wire [31:0] micro_lba;
    wire micro_rd;
    wire micro_wr;
    wire micro_ack;
    wire [7:0] micro_din;
    wire disk = img_size >= 64'd327680 & img_size < 64'd328704;
    wire [63:0] tape3_size = disk ? 64'd0 : img_size;
    reg tape3_r = 1'b0;

    always @(posedge clk)
        if (img_mounted[3])
            tape3_r <= ~disk;

    assign tape3 = tape3_r;
    assign disk3_size = disk ? img_size : 64'd0;

    hx20_microcassette hx20_microcassette(
        .clk(clk),
        .reset(init),
        .active(micro),
        .slave_cycles(slave_cycles),
        .p4_out(slave_p4),
        .p40(micro_p40),
        .p46(micro_p46),
        .mi1(micro_count),
        .deck_at_bot(at_start),
        .deck_at_eot(at_end),
        .deck_inserted(micro_inserted),
        .deck_rate(micro_rate),
        .deck_step(micro_step),
        .deck_motor(micro_motor),
        .deck_rec(micro_rec),
        .deck_wind_back(micro_back),
        .deck_wind_fwd(micro_forward),
        .deck_rewind(),
        .state_dbg()
    );

    hx20_tape_player external_player(
        .clk(clk),
        .reset(init),
        .img_mounted(img_mounted[1]),
        .img_readonly(1'b0),
        .img_size(img_size),
        .sd_lba(tape_lba),
        .sd_rd(tape_rd),
        .sd_wr(tape_wr),
        .sd_ack(tape_ack),
        .sd_buff_addr(sd_buff_addr),
        .sd_buff_dout(sd_buff_dout),
        .sd_buff_din(tape_din),
        .sd_buff_wr(sd_buff_wr),
        .rewind(tape_rewind),
        .wind_back(tape_back),
        .wind_fwd(tape_forward),
        .wind_secs(8'd10),
        .step(external_step),
        .motor(external_motor),
        .tape_out(external_out),
        .tape_out_en(external_out_en),
        .rec_req(1'b0),
        .level(tape_level),
        .inserted(tape_inserted),
        .mounted(tape_mounted),
        .recording(tape_recording),
        .at_bot(),
        .at_eot(),
        .rate(tape_rate),
        .state_dbg(),
        .blk_dbg(),
        .counter_bcd(tape_position),
        .total_bcd(tape_length)
    );

    hx20_tape_player micro_player(
        .clk(clk),
        .reset(init),
        .img_mounted(img_mounted[3]),
        .img_readonly(1'b0),
        .img_size(tape3_size),
        .sd_lba(micro_lba),
        .sd_rd(micro_rd),
        .sd_wr(micro_wr),
        .sd_ack(micro_ack),
        .sd_buff_addr(sd_buff_addr),
        .sd_buff_dout(sd_buff_dout),
        .sd_buff_din(micro_din),
        .sd_buff_wr(sd_buff_wr),
        .rewind(1'b0),
        .wind_back(micro_back),
        .wind_fwd(micro_forward),
        .wind_secs(8'd1),
        .step(micro_step),
        .motor(micro_motor),
        .tape_out(slave_p21),
        .tape_out_en(1'b0),
        .rec_req(micro_rec),
        .level(micro_tape_level),
        .inserted(micro_inserted),
        .mounted(micro_mounted),
        .recording(micro_recording),
        .at_bot(at_start),
        .at_eot(at_end),
        .rate(micro_rate),
        .state_dbg(),
        .blk_dbg(),
        .counter_bcd(micro_position),
        .total_bcd(micro_length)
    );

    assign tape_running = external_motor | micro_motor;
    assign tape_sound = external_motor & (tape_recording ? external_out : tape_level) ^
        micro_motor & (micro_recording ? slave_p21 : micro_tape_level);
    wire motor = tape_running;
`else
    // A single player for the external cassette and for the microcassette
    wire motor = micro ? micro_motor : external_motor;
    wire out_level = micro ? slave_p21 : external_out;

    assign tape3 = 1'b0;
    assign disk3_size = img_size;

    hx20_microcassette hx20_microcassette(
        .clk(clk),
        .reset(init),
        .active(micro),
        .slave_cycles(slave_cycles),
        .p4_out(slave_p4),
        .p40(micro_p40),
        .p46(micro_p46),
        .mi1(micro_count),
        .deck_at_bot(at_start),
        .deck_at_eot(at_end),
        .deck_inserted(tape_inserted),
        .deck_rate(tape_rate),
        .deck_step(micro_step),
        .deck_motor(micro_motor),
        .deck_rec(micro_rec),
        .deck_wind_back(micro_back),
        .deck_wind_fwd(micro_forward),
        .deck_rewind(),
        .state_dbg()
    );

    hx20_tape_player hx20_tape_player(
        .clk(clk),
        .reset(init),
        .img_mounted(img_mounted[1]),
        .img_readonly(1'b0),
        .img_size(img_size),
        .sd_lba(tape_lba),
        .sd_rd(tape_rd),
        .sd_wr(tape_wr),
        .sd_ack(tape_ack),
        .sd_buff_addr(sd_buff_addr),
        .sd_buff_dout(sd_buff_dout),
        .sd_buff_din(tape_din),
        .sd_buff_wr(sd_buff_wr),
        .rewind(tape_rewind),
        .wind_back(micro ? micro_back : tape_back),
        .wind_fwd(micro ? micro_forward : tape_forward),
        .wind_secs(micro ? 8'd1 : 8'd10),
        .step(micro ? micro_step : external_step),
        .motor(motor),
        .tape_out(out_level),
        .tape_out_en(~micro & external_out_en),
        .rec_req(micro_rec),
        .level(tape_level),
        .inserted(tape_inserted),
        .mounted(tape_mounted),
        .recording(tape_recording),
        .at_bot(at_start),
        .at_eot(at_end),
        .rate(tape_rate),
        .state_dbg(),
        .blk_dbg(),
        .counter_bcd(tape_position),
        .total_bcd(tape_length)
    );

    assign tape_running = motor;
    assign tape_sound = motor & (tape_recording ? out_level : tape_level);
`endif

    // below $0100 the data comes from the block RAM, in two clocks
    reg [2:0] regs_wait;

    always @(posedge clk)
        regs_wait <= {regs_wait[1:0], bk_rd & bk_addr < 15'h0100};

    hx20_backup hx20_backup(
        .clk(clk),
        .reset(init),
        .img_mounted(img_mounted[0]),
        .img_readonly(1'b0),
        .img_size(img_size),
        .sd_lba(bk_lba),
        .sd_rd(bk_sd_rd),
        .sd_wr(bk_sd_wr),
        .sd_ack(bk_ack),
        .sd_buff_addr(sd_buff_addr),
        .sd_buff_dout(sd_buff_dout),
        .sd_buff_din(bk_din),
        .sd_buff_wr(sd_buff_wr),
        .cpu_addr(addr0),
        .cpu_rw(rw0),
        .ready(rom_loaded),
        .flush(release_keys),
        .defer(motor),
        .hold(backup_hold),
        .active(),
        .bk_addr(bk_addr),
        .bk_we(bk_we),
        .bk_wdata(bk_wdata),
        .bk_rd(bk_rd),
        .bk_valid(bk_addr < 15'h0100 ? regs_wait[2] : aux_done),
        .bk_rdata(bk_addr < 15'h0100 ? bk_regs : aux_dout)
    );

    ///////////////////   TF-20   ///////////////////

    // It has its own power switch, and a reset of the computer does not change it. Without its ROM
    // it stays off.
    wire fd_rom_wr = rom_download & ioctl_wr & ioctl_addr[24:11] == 14'd18;
    reg fd_rom;
    wire [31:0] fd_lba [0:1];
    wire [7:0] fd_sd_din [0:1];
    wire [1:0] fd_sd_rd;
    wire [1:0] fd_sd_wr;
    wire [3:0] ack;

    initial fd_rom = 1'b0;

    always @(posedge clk) begin
        if (fd_rom_wr & &ioctl_addr[10:0])
            fd_rom <= 1'b1;
    end

    assign fd_on = tf20_on & fd_rom;

    tf20 #(
        .CLK_KHZ(50_000))
    tf20(
        .clk(clk),
        .reset(init | ~fd_on | ~rom_loaded),
        .ce_16x(e_ce),
        .rxd(sci_route | txd0),
        .txd(fd_txd),
        .rom_wr(fd_rom_wr),
        .rom_addr(ioctl_addr[10:0]),
        .rom_data(ioctl_dout),
        .mem_rd(fd_rd),
        .mem_wr(fd_wr),
        .mem_addr(fd_addr),
        .mem_din(fd_din),
        .mem_dout(fd_dout),
        .mem_done(fd_done),
        .img_mounted(img_mounted[3:2]),
        .img_readonly(1'b0),
        .img_size(img_mounted[3] ? disk3_size : img_size),
        .sd_lba(fd_lba),
        .sd_rd(fd_sd_rd),
        .sd_wr(fd_sd_wr),
        .sd_ack({ack[3] & ~tape3, ack[2]}),
        .sd_buff_addr(sd_buff_addr),
        .sd_buff_dout(sd_buff_dout),
        .sd_buff_din(fd_sd_din),
        .sd_buff_wr(sd_buff_wr),
        .busy(floppy_busy)
    );

    assign bk_ack = ack[0];
    assign tape_ack = ack[1];
`ifdef DUAL_TAPE
    assign micro_ack = ack[3] & tape3;
    assign lba3 = tape3 ? micro_lba : fd_lba[1];
    assign rd3 = tape3 ? micro_rd : fd_sd_rd[1];
    assign wr3 = tape3 ? micro_wr : fd_sd_wr[1];
    assign din3 = tape3 ? micro_din : fd_sd_din[1];
`else
    assign lba3 = fd_lba[1];
    assign rd3 = fd_sd_rd[1];
    assign wr3 = fd_sd_wr[1];
    assign din3 = fd_sd_din[1];
`endif

    sd_mux sd_mux(
        .clk(clk),
        .tape3(tape3),
        .lba('{bk_lba, tape_lba, fd_lba[0], lba3}),
        .mounted(img_mounted),
        .rd({rd3, fd_sd_rd[0], tape_rd, bk_sd_rd}),
        .wr({wr3, fd_sd_wr[0], tape_wr, bk_sd_wr}),
        .din('{bk_din, tape_din, fd_sd_din[0], din3}),
        .ack(ack),
        .sd_lba(sd_lba),
        .sd_rd(sd_rd),
        .sd_wr(sd_wr),
        .sd_din(sd_buff_din),
        .sd_ack(sd_ack)
    );

    ///////////////////   VIDEO   ///////////////////

    wire ce_pix;
    wire [9:0] hcnt;
    wire [9:0] vcnt;
    wire ext_area;
    wire ext_dot;
    wire ext_colour;
    wire [2:0] ext_code;
    wire [1:0] ext_gap0;
    wire [1:0] ext_gap1;

`ifndef NO_EXT_DISPLAY
    // its characters are the ones of the computer, from the last 2 KB of the ROM
    hx20_display hx20_display(
        .clk(clk),
        .reset(reset | ~rom_loaded),
        .ce_16x(e_ce),
        .enable(ext_on),
        .wide(ext_wide),
        .rxd(sci_route | txd0),
        .txd(ext_txd),
        .rom_wr(rom_wr & &ioctl_addr[14:11]),
        .rom_addr(ioctl_addr[10:0]),
        .rom_data(ioctl_dout),
        .rom_ready(rom_loaded),
        .ce_pix(ce_pix),
        .hcnt(hcnt),
        .vcnt(vcnt),
        .vid_area(ext_area),
        .vid_on(ext_dot),
        .vid_col(ext_colour),
        .vid_code(ext_code),
        .vid_gap0(ext_gap0),
        .vid_gap1(ext_gap1)
    );
    wire ext_active = ext_on;
`else
    assign ext_txd = 1'b1;
    assign {ext_area, ext_dot, ext_colour, ext_code, ext_gap0, ext_gap1} = 10'd0;
    wire ext_active = 1'b0;
`endif

    video video(
        .clk(clk),
        .lcd_x(lcd_x),
        .lcd_y(lcd_y),
        .lcd_on(lcd_on),
        .ext_on(ext_active),
        .deck(deck),
        .ce(ce_pix),
        .hcnt(hcnt),
        .vcnt(vcnt),
        .ext_area(ext_active & ext_area),
        .ext_dot(ext_dot),
        .ext_colour(ext_colour),
        .ext_code(ext_code),
        .ext_gap0(ext_gap0),
        .ext_gap1(ext_gap1),
        .tape_show(tape_mounted),
        .tape_micro(tape_micro),
`ifdef DUAL_TAPE
        .tape_motor(external_motor),
        .tape2_show(micro_mounted),
        .tape2_motor(micro_motor),
        .tape2_recording(micro_recording),
        .tape2_position(micro_position),
        .tape2_length(micro_length),
`else
        .tape_motor(motor),
        .tape2_show(1'b0),
        .tape2_motor(1'b0),
        .tape2_recording(1'b0),
        .tape2_position(16'd0),
        .tape2_length(16'd0),
`endif
        .tape_recording(tape_recording),
        .tape_position(tape_position),
        .tape_length(tape_length),
        .hs(hs),
        .vs(vs),
        .hb(hb),
        .vb(vb),
        .r(r),
        .g(g),
        .b(b),
        .dot_hs(dot_hs),
        .dot_vs(dot_vs),
        .dot_hb(dot_hb),
        .dot_vb(dot_vb),
        .dot_r(dot_r),
        .dot_g(dot_g),
        .dot_b(dot_b)
    );

endmodule
