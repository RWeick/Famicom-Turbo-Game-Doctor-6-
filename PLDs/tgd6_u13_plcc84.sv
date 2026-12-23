// SPDX-License-Identifier: MIT
// Physical PLCC-84 wrapper for tgd6_u13_core.

`timescale 1ns/1ps
`default_nettype none

module tgd6_u13_plcc84 (
    input  wire pin01_vss,
    input  wire pin02_vss,
    input  wire pin03_prg_a10,
    input  wire pin04_prg_a12,
    input  wire pin05_prg_a9,
    output wire pin06_prg_a13_game,
    input  wire pin07_prg_a8,
    output wire pin08_prg_a14_game,
    input  wire pin09_prg_a7,
    inout  wire pin10_prg_d7,
    input  wire pin11_prg_a6,
    inout  wire pin12_prg_d6,
    inout  wire pin13_prg_d5,
    input  wire pin14_prg_a5,
    input  wire pin15_prg_a4,
    inout  wire pin16_prg_d4,
    input  wire pin17_prg_a3,
    inout  wire pin18_prg_d3,
    input  wire pin19_prg_a2,
    inout  wire pin20_prg_d2,
    input  wire pin21_vdd,
    input  wire pin22_vss,
    input  wire pin23_prg_a1,
    inout  wire pin24_prg_d1,
    input  wire pin25_prg_a0,
    inout  wire pin26_prg_d0,
    input  wire pin27_prg_rw,
    output wire pin28_prg_ce_game_n,
    output wire pin29_chr_read_game_n,
    input  wire pin30_chr_write_n,
    input  wire pin31_ciram_a10_game,
    input  wire pin32_chr_a10,
    input  wire pin33_chr_a12,
    input  wire pin34_chr_a11,
    input  wire pin35_chr_read_sys_n,
    output wire pin36_ciram_a10_sys,
    output wire pin37_dram1_a5_en,
    output wire pin38_dram1_a3_en,
    output wire pin39_dram1_a6_en,
    output wire pin40_dram1_we_n,
    output wire pin41_dram1_a2_en,
    input  wire pin42_vdd,
    input  wire pin43_vss,
    output wire pin44_dram1_oe_n,
    output wire pin45_bios_en_n,
    output wire pin46_dram1_a1_en,
    inout  wire pin47_gamesaver_p23,
    inout  wire pin48_gamesaver_p28,
    inout  wire pin49_gamesaver_u1_clk,
    inout  wire pin50_gamesaver_rom_ce_oe_n,
    inout  wire pin51_gamesaver_p21,
    input  wire pin52_prg_a14_sys,
    output wire pin53_regdecode_en,
    input  wire pin54_vss,
    input  wire pin55_prg_a13_sys,
    output wire pin56_dram2_cas1_n,
    output wire pin57_dram2_cas2_n,
    input  wire pin58_button_n,
    inout  wire pin59_nc,
    inout  wire pin60_nc,
    inout  wire pin61_irq_n,
    input  wire pin62_clk_20m,
    input  wire pin63_vdd,
    input  wire pin64_vss,
    input  wire pin65_vss,
    output wire pin66_dram2_a8,
    output wire pin67_dram2_a0,
    output wire pin68_dram2_a7,
    output wire pin69_dram2_a1,
    output wire pin70_dram2_a6,
    output wire pin71_dram2_a2,
    output wire pin72_dram2_a5,
    output wire pin73_dram2_a3,
    output wire pin74_dram2_a4,
    output wire pin75_dram2_ras_n,
    output wire pin76_dram2_oe_n,
    input  wire pin77_prg_ce_sys_n,
    output wire pin78_dram2_we_n,
    input  wire pin79_pwr_sense,
    input  wire pin80_delay_in,
    output wire pin81_delay_out,
    input  wire pin82_prg_a11,
    input  wire pin83_m2,
    input  wire pin84_vdd
);

    wire [14:0] prg_a = {
        pin52_prg_a14_sys,
        pin55_prg_a13_sys,
        pin04_prg_a12,
        pin82_prg_a11,
        pin03_prg_a10,
        pin05_prg_a9,
        pin07_prg_a8,
        pin09_prg_a7,
        pin11_prg_a6,
        pin14_prg_a5,
        pin15_prg_a4,
        pin17_prg_a3,
        pin19_prg_a2,
        pin23_prg_a1,
        pin25_prg_a0
    };

    wire [7:0] prg_d;
    tran d7_tran(prg_d[7], pin10_prg_d7);
    tran d6_tran(prg_d[6], pin12_prg_d6);
    tran d5_tran(prg_d[5], pin13_prg_d5);
    tran d4_tran(prg_d[4], pin16_prg_d4);
    tran d3_tran(prg_d[3], pin18_prg_d3);
    tran d2_tran(prg_d[2], pin20_prg_d2);
    tran d1_tran(prg_d[1], pin24_prg_d1);
    tran d0_tran(prg_d[0], pin26_prg_d0);

    wire [8:0] dram2_a;
    wire irq_drive_low;
    wire gamesaver_u1_clk;
    wire gamesaver_rom_ce_oe_n;
    wire gamesaver_p21;

    assign pin49_gamesaver_u1_clk = gamesaver_u1_clk;
    assign pin50_gamesaver_rom_ce_oe_n = gamesaver_rom_ce_oe_n;
    assign pin51_gamesaver_p21 = gamesaver_p21;
    assign pin61_irq_n = irq_drive_low ? 1'b0 : 1'bz;

    // Pins 47/48 are input/status straps in the measured U13 revision.
    // Pins 59/60 are unbonded/no-connect package locations.
    assign pin47_gamesaver_p23 = 1'bz;
    assign pin48_gamesaver_p28 = 1'bz;
    assign pin59_nc = 1'bz;
    assign pin60_nc = 1'bz;

    assign pin67_dram2_a0 = dram2_a[0];
    assign pin69_dram2_a1 = dram2_a[1];
    assign pin71_dram2_a2 = dram2_a[2];
    assign pin73_dram2_a3 = dram2_a[3];
    assign pin74_dram2_a4 = dram2_a[4];
    assign pin72_dram2_a5 = dram2_a[5];
    assign pin70_dram2_a6 = dram2_a[6];
    assign pin68_dram2_a7 = dram2_a[7];
    assign pin66_dram2_a8 = dram2_a[8];

    tgd6_u13_core core (
        .clk_20m(pin62_clk_20m),
        .pwr_sense(pin79_pwr_sense),
        .button_n(pin58_button_n),
        .prg_a(prg_a),
        .prg_d(prg_d),
        .prg_rw(pin27_prg_rw),
        .prg_ce_sys_n(pin77_prg_ce_sys_n),
        .m2(pin83_m2),
        .prg_a13_game(pin06_prg_a13_game),
        .prg_a14_game(pin08_prg_a14_game),
        .prg_ce_game_n(pin28_prg_ce_game_n),
        .chr_a10(pin32_chr_a10),
        .chr_a11(pin34_chr_a11),
        .chr_a12(pin33_chr_a12),
        .chr_read_sys_n(pin35_chr_read_sys_n),
        .chr_write_n(pin30_chr_write_n),
        .ciram_a10_game(pin31_ciram_a10_game),
        .chr_read_game_n(pin29_chr_read_game_n),
        .ciram_a10_sys(pin36_ciram_a10_sys),
        .dram1_a1_en(pin46_dram1_a1_en),
        .dram1_a2_en(pin41_dram1_a2_en),
        .dram1_a3_en(pin38_dram1_a3_en),
        .dram1_a5_en(pin37_dram1_a5_en),
        .dram1_a6_en(pin39_dram1_a6_en),
        .dram1_oe_n(pin44_dram1_oe_n),
        .dram1_we_n(pin40_dram1_we_n),
        .bios_en_n(pin45_bios_en_n),
        .regdecode_en(pin53_regdecode_en),
        .gamesaver_p23(pin47_gamesaver_p23),
        .gamesaver_p28(pin48_gamesaver_p28),
        .gamesaver_u1_clk(gamesaver_u1_clk),
        .gamesaver_rom_ce_oe_n(gamesaver_rom_ce_oe_n),
        .gamesaver_p21(gamesaver_p21),
        .irq_drive_low(irq_drive_low),
        .dram2_a(dram2_a),
        .dram2_ras_n(pin75_dram2_ras_n),
        .dram2_cas1_n(pin56_dram2_cas1_n),
        .dram2_cas2_n(pin57_dram2_cas2_n),
        .dram2_oe_n(pin76_dram2_oe_n),
        .dram2_we_n(pin78_dram2_we_n),
        .delay_in(pin80_delay_in),
        .delay_out(pin81_delay_out)
    );

    wire _unused_supplies = pin01_vss ^ pin02_vss ^ pin21_vdd ^ pin22_vss ^
                            pin42_vdd ^ pin43_vss ^ pin54_vss ^ pin63_vdd ^
                            pin64_vss ^ pin65_vss ^ pin84_vdd;

endmodule

`default_nettype wire
