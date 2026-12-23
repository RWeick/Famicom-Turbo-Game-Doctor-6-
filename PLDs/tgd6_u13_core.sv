// SPDX-License-Identifier: MIT
//
// Functional reconstruction of the Venus/Toshiba TC17G022 U13 used by the
// Turbo Game Doctor 6+.  The logic in this file is derived from measurements
// on the physical ASIC.  It models the digital pin behavior; the external RC
// network on delay_in/delay_out remains an analog board-level component.

`timescale 1ns/1ps
`default_nettype none

module tgd6_u13_core (
    input  logic        clk_20m,
    input  logic        pwr_sense,
    input  logic        button_n,

    input  logic [14:0] prg_a,
    inout  wire  [7:0]  prg_d,
    input  logic        prg_rw,
    input  logic        prg_ce_sys_n,
    input  logic        m2,

    output logic        prg_a13_game,
    output logic        prg_a14_game,
    output logic        prg_ce_game_n,

    input  logic        chr_a10,
    input  logic        chr_a11,
    input  logic        chr_a12,
    input  logic        chr_read_sys_n,
    input  logic        chr_write_n,
    input  logic        ciram_a10_game,
    output logic        chr_read_game_n,
    output logic        ciram_a10_sys,

    output logic        dram1_a1_en,
    output logic        dram1_a2_en,
    output logic        dram1_a3_en,
    output logic        dram1_a5_en,
    output logic        dram1_a6_en,
    output logic        dram1_oe_n,
    output logic        dram1_we_n,

    output logic        bios_en_n,
    output logic        regdecode_en,

    input  logic        gamesaver_p23,
    input  logic        gamesaver_p28,
    output logic        gamesaver_u1_clk,
    output logic        gamesaver_rom_ce_oe_n,
    output logic        gamesaver_p21,

    output logic        irq_drive_low,

    output logic [8:0]  dram2_a,
    output logic        dram2_ras_n,
    output logic        dram2_cas1_n,
    output logic        dram2_cas2_n,
    output logic        dram2_oe_n,
    output logic        dram2_we_n,

    input  logic        delay_in,
    output logic        delay_out
);

    wire [15:0] cpu_addr = {~prg_ce_sys_n, prg_a};
    wire [7:0]  cpu_data = prg_d;
    wire        cpu_read = m2 && prg_rw;
    // State is captured on posedge m2, so /RW alone qualifies writes inside
    // those edge-triggered blocks.  Including m2 in a cascaded combinational
    // write strobe creates a zero-delay simulation race at that same edge.
    wire        write_cycle = !prg_rw;

    logic [1:0] runtime_route;
    logic       runtime_flag7;
    logic       button_event;
    logic       runtime_flag4;

    logic [7:0] tgd_mode;
    logic [7:0] saved_runtime;
    logic [7:0] saved_mode;

    logic [7:0] cfg1_readback;
    logic [7:0] cfg2_readback;
    logic [1:0] cfg2_addr_bits;

    logic [7:0] prg_window_latch [0:3];
    logic [7:0] active_prg_latch;
    logic [4:0] chr_bank_low [0:7];
    logic [1:0] chr8k;

    logic [15:0] irq_counter;
    logic [15:0] irq_target;
    logic        irq_enabled;
    logic        irq_pending;

    wire wr_cfg1 = write_cycle && (cpu_addr >= 16'h42fc) &&
                   (cpu_addr <= 16'h42ff);
    wire wr_cfg2 = write_cycle && (cpu_addr >= 16'h43fc) &&
                   (cpu_addr <= 16'h43ff);
    wire wr_chr_bank = write_cycle && (cpu_addr >= 16'h4400) &&
                       (cpu_addr <= 16'h4407);
    wire wr_upper = write_cycle && (cpu_addr >= 16'h8000);
    wire wr_upper_latch = wr_upper && cfg1_readback[1];

    integer init_i;
    initial begin
        // These values reproduce the observed first-powered probe.  The
        // pwr_sense input intentionally does not clear these retained banks.
        for (init_i = 0; init_i < 8; init_i = init_i + 1)
            chr_bank_low[init_i] = 5'h1f;
        for (init_i = 0; init_i < 4; init_i = init_i + 1)
            prg_window_latch[init_i] = 8'h00;
        active_prg_latch = 8'h00;
        saved_runtime = 8'h00;
        saved_mode = 8'h00;
    end

    // NES power-sense resets only the route/configuration portion.  The bank
    // latches and the two software-save bytes survive this signal physically.
    always_ff @(posedge m2 or negedge pwr_sense) begin
        if (!pwr_sense) begin
            runtime_route  <= 2'b11;
            runtime_flag7  <= 1'b1;
            button_event   <= 1'b0;
            runtime_flag4  <= 1'b0;
            tgd_mode       <= 8'h03;
            cfg1_readback  <= 8'h80;
            cfg2_readback  <= 8'h00;
            cfg2_addr_bits <= 2'b11;
        end else begin
            if (!button_n)
                button_event <= 1'b1;

            if (write_cycle && (cpu_addr == 16'h4410)) begin
                runtime_route[0] <= cpu_data[0];
                runtime_route[1] <= cpu_data[1] | cpu_data[0] |
                                    runtime_route[0];
                runtime_flag7 <= cpu_data[7];
                runtime_flag4 <= cpu_data[4];
                if (button_n)
                    button_event <= cpu_data[6];
            end

            if (wr_cfg2) begin
                cfg2_readback  <= cpu_data;
                cfg2_addr_bits <= cpu_addr[1:0];
                runtime_route[0] <= 1'b0;
            end

            if (wr_cfg1) begin
                cfg1_readback <= {cpu_data[7:4], 2'b00, cpu_addr[1:0]};
                if (!runtime_route[0])
                    runtime_route[1] <= 1'b0;
            end

            if (write_cycle && (cpu_addr == 16'h4411))
                tgd_mode <= cpu_data;
        end
    end

    // Retained U13 storage.  Writes to $4400-$4407 store the low five CHR-bank
    // bits; D7:D5 live in the two external 74LS670s on the TGD6+ main board.
    always_ff @(posedge m2) begin
        if (wr_chr_bank)
            chr_bank_low[cpu_addr[2:0]] <= cpu_data[4:0];

        if (wr_upper_latch) begin
            prg_window_latch[cpu_addr[14:13]] <= cpu_data;
            active_prg_latch <= cpu_data;
        end

        if (write_cycle && (cpu_addr == 16'h4412))
            saved_runtime <= cpu_data;
        if (write_cycle && (cpu_addr == 16'h4413))
            saved_mode <= cpu_data;
    end

    // The 8 KiB CHR-bank latch is reset by power sense and has mapper-mode
    // side effects on upper PRG-latch writes.
    always_ff @(posedge m2 or negedge pwr_sense) begin
        if (!pwr_sense) begin
            chr8k <= 2'b00;
        end else if (wr_cfg2) begin
            chr8k <= cpu_data[1:0];
        end else if (wr_upper_latch) begin
            case (cfg1_readback[7:5])
                3'd1, 3'd4, 3'd5: chr8k <= cpu_data[1:0];
                3'd3:             chr8k <= cpu_data[5:4];
                default:          chr8k <= chr8k;
            endcase
        end
    end

    // Physical IRQ: $440C acknowledges; a non-negative high-byte write resets
    // the live count to $8000 and disables it.  A negative target enables an
    // M2 up-counter.  $440D changes only the target low byte and does not ack.
    always_ff @(posedge m2 or negedge pwr_sense) begin
        if (!pwr_sense) begin
            irq_counter <= 16'h8000;
            irq_target  <= 16'h0000;
            irq_enabled <= 1'b0;
            irq_pending <= 1'b0;
        end else if (write_cycle && (cpu_addr == 16'h440c)) begin
            irq_target[15:8] <= cpu_data;
            irq_pending <= 1'b0;
            if (!cpu_data[7]) begin
                irq_counter <= 16'h8000;
                irq_enabled <= 1'b0;
            end else begin
                irq_enabled <= 1'b1;
            end
        end else if (write_cycle && (cpu_addr == 16'h440d)) begin
            irq_target[7:0] <= cpu_data;
        end else if (irq_enabled) begin
            irq_counter <= irq_counter + 16'h0001;
            if ((irq_counter + 16'h0001) == irq_target)
                irq_pending <= 1'b1;
        end
    end

    assign irq_drive_low = irq_pending;

    // Five low CHR-bank bits presented to U2/U5/U11 on the original board.
    logic [4:0] active_chr_bank;
    always_comb begin
        if (tgd_mode[6])
            active_chr_bank = chr_bank_low[{chr_a12, chr_a11, chr_a10}];
        else
            active_chr_bank = {chr8k, chr_a12, chr_a11, chr_a10};

        dram1_a1_en = active_chr_bank[0];
        dram1_a2_en = active_chr_bank[1];
        dram1_a3_en = active_chr_bank[2];
        dram1_a6_en = active_chr_bank[3];
        dram1_a5_en = active_chr_bank[4];
    end

    // Register read bus.  $4400-$4407 drive only U13's low five bank bits;
    // external U11 supplies the remaining current-bank path at $4420.
    logic [7:0] reg_read_data;
    logic [7:0] reg_read_mask;
    always_comb begin
        reg_read_data = 8'h00;
        reg_read_mask = 8'h00;

        if ((cpu_addr >= 16'h4400) && (cpu_addr <= 16'h4407)) begin
            reg_read_mask = 8'h1f;
            if (tgd_mode[6])
                reg_read_data[4:0] =
                    chr_bank_low[{chr_a12, chr_a11, chr_a10}];
            else
                reg_read_data[4:0] = chr_bank_low[cpu_addr[2:0]];
        end else if ((cpu_addr >= 16'h4408) &&
                     (cpu_addr <= 16'h440b)) begin
            reg_read_mask = 8'hff;
            reg_read_data = prg_window_latch[cpu_addr[1:0]] & 8'hfc;
        end else begin
            case (cpu_addr)
                16'h440c, 16'h440d, 16'h440e: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = 8'h00;
                end
                16'h440f: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = 8'h02;
                end
                16'h4410: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = {runtime_flag7, button_event, pwr_sense,
                                     runtime_flag4, gamesaver_p28,
                                     gamesaver_p23, runtime_route};
                end
                16'h4411: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = tgd_mode;
                end
                16'h4412: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = saved_runtime;
                end
                16'h4413: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = saved_mode;
                end
                16'h4414: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = cfg2_readback;
                end
                16'h4415: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = cfg1_readback;
                end
                16'h4416: begin
                    reg_read_mask = 8'hff;
                    reg_read_data = {1'b0, cfg2_readback[6], 3'b000,
                                     cfg2_readback[1:0],
                                     cfg2_addr_bits[0]};
                end
                default: begin
                    reg_read_mask = 8'h00;
                    reg_read_data = 8'h00;
                end
            endcase
        end
    end

    genvar data_bit;
    generate
        for (data_bit = 0; data_bit < 8; data_bit = data_bit + 1) begin : g_dbus
            assign prg_d[data_bit] =
                (cpu_read && reg_read_mask[data_bit]) ?
                reg_read_data[data_bit] : 1'bz;
        end
    endgenerate

    // Runtime CPU target routing and the two BIOS windows.
    logic game_upper_selected;
    logic game_lower_selected;
    logic internal_prg_selected;
    always_comb begin
        game_upper_selected = (runtime_route == 2'b11) && !prg_ce_sys_n;
        game_lower_selected = (runtime_route == 2'b10) &&
                              (cpu_addr >= 16'h6000) &&
                              (cpu_addr <= 16'h7fff) && tgd_mode[2] &&
                              (tgd_mode[1:0] != 2'b11) && m2;
        prg_ce_game_n = !(game_upper_selected || game_lower_selected);

        if (game_upper_selected) begin
            prg_a13_game = prg_a[13];
            prg_a14_game = prg_a[14];
        end else if (game_lower_selected) begin
            prg_a13_game = tgd_mode[0];
            prg_a14_game = tgd_mode[1];
        end else if ((cpu_addr >= 16'h6000) &&
                     (runtime_route != 2'b11)) begin
            prg_a13_game = 1'b1;
            prg_a14_game = 1'b0;
        end else begin
            // Measured inactive-address behavior below /ROMSEL.
            prg_a13_game = prg_a[13] | !prg_a[14];
            prg_a14_game = prg_a[14];
        end

        bios_en_n = 1'b1;
        if (m2 && prg_rw) begin
            if ((cpu_addr >= 16'h4800) && (cpu_addr <= 16'h4fff) &&
                !tgd_mode[3])
                bios_en_n = 1'b0;
            else if ((runtime_route == 2'b10) &&
                     (cpu_addr >= 16'he000))
                bios_en_n = 1'b0;
        end

        gamesaver_rom_ce_oe_n = !(
            m2 && prg_rw && tgd_mode[3] &&
            (cpu_addr >= 16'h4800) && (cpu_addr <= 16'h4fff));

        internal_prg_selected = 1'b0;
        if (runtime_route == 2'b00) begin
            internal_prg_selected = (cpu_addr >= 16'h8000);
        end else if (runtime_route == 2'b10) begin
            if ((cpu_addr >= 16'h8000) && (cpu_addr <= 16'hdfff))
                internal_prg_selected = 1'b1;
            else if ((cpu_addr >= 16'h6000) && (cpu_addr <= 16'h7fff) &&
                     !tgd_mode[2])
                internal_prg_selected = 1'b1;
        end
    end

    assign regdecode_en = m2;
    assign gamesaver_u1_clk = !(
        m2 && ((cpu_addr[15:8] == 8'h41) ||
               (cpu_addr[15:8] == 8'h45)));
    assign gamesaver_p21 = 1'b0;

    assign chr_read_game_n = chr_read_sys_n | !runtime_route[0];
    assign dram1_oe_n = chr_read_sys_n | runtime_route[0];
    assign dram1_we_n = chr_write_n | !(runtime_route[0] |
                                        runtime_route[1]);

    // Pin 31 receives the cartridge's CIRAM A10 selection; pin 36 drives the
    // Famicom.  Route states with bit 1 set pass the cartridge selection.
    // Internal gameplay uses the two-bit selector {write-address A0, D4}
    // retained in cfg1_readback[0] and cfg1_readback[4]:
    //   00 page 0, 01 page 1, 10 PPU A10, 11 PPU A11.
    always_comb begin
        if (runtime_route[1])
            ciram_a10_sys = ciram_a10_game;
        else if (!cfg1_readback[0])
            ciram_a10_sys = cfg1_readback[4];
        else if (!cfg1_readback[4])
            ciram_a10_sys = chr_a10;
        else
            ciram_a10_sys = chr_a11;
    end

    // Exact five-bit bank equations for all eight latch mapper modes and the
    // two independent-window modes.
    function automatic logic [4:0] mapper_bank(
        input logic [1:0] window
    );
        logic [4:0] result;
        begin
            if (tgd_mode[7]) begin
                result = prg_window_latch[window][6:2];
            end else if (!cfg2_addr_bits[0]) begin
                if (!window[1])
                    result = {cfg2_readback[6],
                              prg_window_latch[window][5:2]};
                else
                    result = {1'b0, prg_window_latch[window][5:2]};
            end else begin
                case (cfg1_readback[7:5])
                    3'd0: begin
                        if (!window[1])
                            result = {1'b0, active_prg_latch[2:0],
                                      window[0]};
                        else
                            result = {4'b0111, window[0]};
                    end
                    3'd1: begin
                        if (!window[1])
                            result = {active_prg_latch[5:2], window[0]};
                        else
                            result = {4'b0111, window[0]};
                    end
                    3'd2: begin
                        if (!window[1])
                            result = {active_prg_latch[3:0], window[0]};
                        else
                            result = {4'b1111, window[0]};
                    end
                    3'd3: begin
                        if (!window[1])
                            result = {4'b1111, window[0]};
                        else
                            result = {active_prg_latch[3:0], window[0]};
                    end
                    3'd4:
                        result = {1'b0, active_prg_latch[5:4], window};
                    3'd5:
                        result = {1'b0, 2'b11, window};
                    3'd6: begin
                        case (window)
                            2'd0: result = {1'b0, active_prg_latch[3:0]};
                            2'd1: result = {1'b0, active_prg_latch[7:4]};
                            default: result = {4'b0111, window[0]};
                        endcase
                    end
                    default: begin
                        case (window)
                            2'd0: result = {1'b0,
                                            active_prg_latch[3:1], 1'b0};
                            2'd1: result = {1'b0,
                                            (active_prg_latch[7:4] |
                                             4'b0001)};
                            default: result = {4'b0111, window[0]};
                        endcase
                    end
                endcase
            end
            mapper_bank = result;
        end
    endfunction

    logic [4:0] selected_prg_bank;
    always_comb begin
        if (runtime_route == 2'b10) begin
            if (tgd_mode[7]) begin
                if (cpu_addr < 16'h8000)
                    selected_prg_bank = 5'b01000;
                else
                    selected_prg_bank = mapper_bank(cpu_addr[14:13]);
            end else begin
                selected_prg_bank = {cfg2_readback[3],
                                     cfg2_readback[5],
                                     cfg2_readback[4],
                                     prg_a[14], prg_a[13]};
            end
        end else begin
            selected_prg_bank = mapper_bank(cpu_addr[14:13]);
        end
    end

    // Free-running 20 MHz DRAM sequence.  U13 does not wait for an M2 access:
    // it continuously alternates one RAS-before-CAS access with one
    // CAS-before-RAS refresh.  Physical output transitions occur about
    // 15-17 ns after these rising clock edges; this functional RTL omits that
    // gate delay.
    //
    //   phase 0  access /RAS falls
    //   phase 1  row -> column address mux
    //   phase 2  selected /CAS falls
    //   phase 4  access /RAS rises
    //   phase 5  unselected /CAS falls for refresh
    //   phase 6  refresh /RAS falls; address returns to row
    //   phase 8  both /CAS outputs rise
    //   phase 9  refresh /RAS rises
    //
    // The rising edge leaving phase 10 samples M2.  M2 high selects phase 0
    // (11 clocks total); M2 low selects phases 11/12 and then phase 0
    // (13 clocks total).  Physical transition captures bracketed the input
    // setup boundary: a change about 94 ns before this edge was accepted,
    // while a rise about 4 ns before it was deferred to the next cycle.
    logic [3:0] d2_phase;
    logic       d2_running;

    always_ff @(posedge clk_20m or negedge pwr_sense) begin
        if (!pwr_sense) begin
            d2_phase   <= 4'd0;
            d2_running <= 1'b0;
        end else if (!d2_running) begin
            d2_phase   <= 4'd0;
            d2_running <= 1'b1;
        end else if ((d2_phase == 4'd10) && m2) begin
            d2_phase <= 4'd0;
        end else if (d2_phase == 4'd12) begin
            d2_phase <= 4'd0;
        end else begin
            d2_phase <= d2_phase + 4'd1;
        end
    end

    always_comb begin
        dram2_a = 9'h000;
        if (pwr_sense && d2_running &&
            !(!m2 && ((d2_phase == 4'd10) ||
                      (d2_phase == 4'd11)))) begin
            if ((d2_phase >= 4'd1) && (d2_phase <= 4'd5)) begin
                dram2_a[0] = prg_a[3];
                dram2_a[1] = prg_a[2];
                dram2_a[2] = prg_a[1];
                dram2_a[3] = prg_a[0];
                dram2_a[4] = selected_prg_bank[3];
                dram2_a[5] = prg_a[11];
                dram2_a[6] = prg_a[10];
                dram2_a[7] = prg_a[9];
                dram2_a[8] = prg_a[8];
            end else begin
                dram2_a[0] = prg_a[7];
                dram2_a[1] = prg_a[6];
                dram2_a[2] = prg_a[5];
                dram2_a[3] = prg_a[4];
                dram2_a[4] = selected_prg_bank[4];
                dram2_a[5] = selected_prg_bank[2];
                dram2_a[6] = selected_prg_bank[1];
                dram2_a[7] = selected_prg_bank[0];
                dram2_a[8] = prg_a[12];
            end
        end

        dram2_ras_n  = 1'b1;
        dram2_cas1_n = 1'b1;
        dram2_cas2_n = 1'b1;
        dram2_oe_n   = 1'b1;
        dram2_we_n   = 1'b1;

        if (pwr_sense && d2_running) begin
            if ((d2_phase <= 4'd3) ||
                ((d2_phase >= 4'd6) && (d2_phase <= 4'd8)))
                dram2_ras_n = 1'b0;

            // Both groups receive the phase-5..7 CAS-before-RAS refresh.
            if ((d2_phase >= 4'd5) && (d2_phase <= 4'd7)) begin
                dram2_cas1_n = 1'b0;
                dram2_cas2_n = 1'b0;
            end

            // The selected group additionally receives the normal access
            // beginning at phase 2, making one continuous phase-2..7 pulse.
            if ((d2_phase >= 4'd2) && (d2_phase <= 4'd4)) begin
                if (tgd_mode[5] | tgd_mode[7])
                    dram2_cas1_n = 1'b0;
                else
                    dram2_cas2_n = 1'b0;
            end

            // Pin 81 is a buffered copy of M2.  The external asymmetric
            // R13/D3/C26 network returns it on pin 80 after about 43.9 ns on
            // assertion and 13.9 ns on release.  /OE and /WE follow that
            // delayed qualifier, not the CAS pulse.
            if (delay_in && internal_prg_selected) begin
                if (prg_rw)
                    dram2_oe_n = 1'b0;
                else
                    dram2_we_n = 1'b0;
            end
        end
    end

    // Board-level simulation should model the measured asymmetric RC path from
    // this buffered M2 output back to delay_in.
    assign delay_out = m2;

endmodule

`default_nettype wire
