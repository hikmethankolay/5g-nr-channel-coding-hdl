// Simulation models of the Xilinx primitives that Verilator cannot read, or only with very much memory, for tools/gateCheck.sh.
// Written from the UltraScale libraries guide, only for the modes that occur in this project. Other modes stop the simulation.
// shortcut: address collisions between two ports are not flagged, use the Vivado simulator (default) where its licence allows it.
module FDRE #(parameter [0:0] INIT = 0, IS_C_INVERTED = 0, IS_D_INVERTED = 0, IS_R_INVERTED = 0) (output reg Q, input C, CE, D, R);
  initial Q = INIT;
  always @(posedge (C ^ IS_C_INVERTED)) if (R ^ IS_R_INVERTED) Q <= 0; else if (CE) Q <= D ^ IS_D_INVERTED;
endmodule
module FDSE #(parameter [0:0] INIT = 1, IS_C_INVERTED = 0, IS_D_INVERTED = 0, IS_S_INVERTED = 0) (output reg Q, input C, CE, D, S);
  initial Q = INIT;
  always @(posedge (C ^ IS_C_INVERTED)) if (S ^ IS_S_INVERTED) Q <= 1; else if (CE) Q <= D ^ IS_D_INVERTED;
endmodule
module LUT1 #(parameter [1:0] INIT = 0) (output O, input I0);
  assign O = INIT[{I0}];
endmodule
module LUT2 #(parameter [3:0] INIT = 0) (output O, input I0, I1);
  assign O = INIT[{I1, I0}];
endmodule
module LUT3 #(parameter [7:0] INIT = 0) (output O, input I0, I1, I2);
  assign O = INIT[{I2, I1, I0}];
endmodule
module LUT4 #(parameter [15:0] INIT = 0) (output O, input I0, I1, I2, I3);
  assign O = INIT[{I3, I2, I1, I0}];
endmodule
module LUT5 #(parameter [31:0] INIT = 0) (output O, input I0, I1, I2, I3, I4);
  assign O = INIT[{I4, I3, I2, I1, I0}];
endmodule
module LUT6 #(parameter [63:0] INIT = 0) (output O, input I0, I1, I2, I3, I4, I5);
  assign O = INIT[{I5, I4, I3, I2, I1, I0}];
endmodule
module MUXF7 (output O, input I0, I1, S);
  assign O = S ? I1 : I0;
endmodule
module MUXF8 (output O, input I0, I1, S);
  assign O = S ? I1 : I0;
endmodule
module SRL16E #(parameter [15:0] INIT = 0, parameter [0:0] IS_CLK_INVERTED = 0) (output Q, input A0, A1, A2, A3, CE, CLK, D);
  reg [15:0] r;
  initial r = INIT;
  always @(posedge (CLK ^ IS_CLK_INVERTED)) if (CE) r <= {r[14:0], D};
  assign Q = r[{A3, A2, A1, A0}];
endmodule
module CARRY8 #(parameter CARRY_TYPE = "SINGLE_CY8") (output [7:0] CO, O, input CI, CI_TOP, input [7:0] DI, S);
  wire [8:0] c;
  assign c[0] = CI;
  genvar g;
  generate for (g = 0; g < 8; g = g + 1) begin : bits
    assign c[g+1] = S[g] ? (g == 4 && CARRY_TYPE == "DUAL_CY4" ? CI_TOP : c[g]) : DI[g];
    assign O[g] = S[g] ^ (g == 4 && CARRY_TYPE == "DUAL_CY4" ? CI_TOP : c[g]);
  end endgenerate
  assign CO = c[8:1];
endmodule
module SRLC32E #(parameter [31:0] INIT = 0, parameter [0:0] IS_CLK_INVERTED = 0) (output Q, Q31, input [4:0] A, input CE, CLK, D);
  reg [31:0] r;
  initial r = INIT;
  always @(posedge (CLK ^ IS_CLK_INVERTED)) if (CE) r <= {r[30:0], D};
  assign Q = r[A];  assign Q31 = r[31];
endmodule
module RAMD32 #(parameter [31:0] INIT = 0, parameter [0:0] IS_CLK_INVERTED = 0) (output O, input CLK, I, RADR0, RADR1, RADR2, RADR3, RADR4,
  WADR0, WADR1, WADR2, WADR3, WADR4, WE);
  reg [31:0] m;
  initial m = INIT;
  always @(posedge (CLK ^ IS_CLK_INVERTED)) if (WE) m[{WADR4, WADR3, WADR2, WADR1, WADR0}] <= I;
  assign O = m[{RADR4, RADR3, RADR2, RADR1, RADR0}];
endmodule
module RAMS32 #(parameter [31:0] INIT = 0, parameter [0:0] IS_CLK_INVERTED = 0) (output O, input ADR0, ADR1, ADR2, ADR3, ADR4, CLK, I, WE);
  reg [31:0] m;
  initial m = INIT;
  always @(posedge (CLK ^ IS_CLK_INVERTED)) if (WE) m[{ADR4, ADR3, ADR2, ADR1, ADR0}] <= I;
  assign O = m[{ADR4, ADR3, ADR2, ADR1, ADR0}];
endmodule
module BUFGCE #(parameter CE_TYPE = "SYNC", SIM_DEVICE = "ULTRASCALE", STARTUP_SYNC = "FALSE", parameter [0:0] IS_CE_INVERTED = 0, IS_I_INVERTED = 0) (output O, input CE, I);
  assign O = I ^ IS_I_INVERTED;
  always @(posedge O) if (!(CE ^ IS_CE_INVERTED)) begin $display("GATE_FAIL %m: gated clock not supported"); $finish; end
endmodule
module RAM32M16 #(parameter [63:0] INIT_A = 0, INIT_B = 0, INIT_C = 0, INIT_D = 0, INIT_E = 0, INIT_F = 0, INIT_G = 0, INIT_H = 0, parameter [0:0] IS_WCLK_INVERTED = 0) (
  output [1:0] DOA, DOB, DOC, DOD, DOE, DOF, DOG, DOH, input [4:0] ADDRA, ADDRB, ADDRC, ADDRD, ADDRE, ADDRF, ADDRG, ADDRH,
  input [1:0] DIA, DIB, DIC, DID, DIE, DIF, DIG, DIH, input WCLK, WE);
  reg [63:0] mA;  initial mA = INIT_A;  assign DOA = mA[{ADDRA, 1'b0} +: 2];
  reg [63:0] mB;  initial mB = INIT_B;  assign DOB = mB[{ADDRB, 1'b0} +: 2];
  reg [63:0] mC;  initial mC = INIT_C;  assign DOC = mC[{ADDRC, 1'b0} +: 2];
  reg [63:0] mD;  initial mD = INIT_D;  assign DOD = mD[{ADDRD, 1'b0} +: 2];
  reg [63:0] mE;  initial mE = INIT_E;  assign DOE = mE[{ADDRE, 1'b0} +: 2];
  reg [63:0] mF;  initial mF = INIT_F;  assign DOF = mF[{ADDRF, 1'b0} +: 2];
  reg [63:0] mG;  initial mG = INIT_G;  assign DOG = mG[{ADDRG, 1'b0} +: 2];
  reg [63:0] mH;  initial mH = INIT_H;  assign DOH = mH[{ADDRH, 1'b0} +: 2];
  always @(posedge (WCLK ^ IS_WCLK_INVERTED)) if (WE) begin
    mA[{ADDRH, 1'b0} +: 2] <= DIA;
    mB[{ADDRH, 1'b0} +: 2] <= DIB;
    mC[{ADDRH, 1'b0} +: 2] <= DIC;
    mD[{ADDRH, 1'b0} +: 2] <= DID;
    mE[{ADDRH, 1'b0} +: 2] <= DIE;
    mF[{ADDRH, 1'b0} +: 2] <= DIF;
    mG[{ADDRH, 1'b0} +: 2] <= DIG;
    mH[{ADDRH, 1'b0} +: 2] <= DIH;
  end
endmodule
module RAMB36E2 #(
  parameter [255:0] INIT_00 = 256'h0, INIT_01 = 256'h0, INIT_02 = 256'h0, INIT_03 = 256'h0, INIT_04 = 256'h0, INIT_05 = 256'h0, INIT_06 = 256'h0, INIT_07 = 256'h0, INIT_08 = 256'h0, INIT_09 = 256'h0, INIT_0A = 256'h0, INIT_0B = 256'h0, INIT_0C = 256'h0, INIT_0D = 256'h0, INIT_0E = 256'h0, INIT_0F = 256'h0, INIT_10 = 256'h0, INIT_11 = 256'h0, INIT_12 = 256'h0, INIT_13 = 256'h0, INIT_14 = 256'h0, INIT_15 = 256'h0, INIT_16 = 256'h0, INIT_17 = 256'h0, INIT_18 = 256'h0, INIT_19 = 256'h0, INIT_1A = 256'h0, INIT_1B = 256'h0, INIT_1C = 256'h0, INIT_1D = 256'h0, INIT_1E = 256'h0, INIT_1F = 256'h0, INIT_20 = 256'h0, INIT_21 = 256'h0, INIT_22 = 256'h0, INIT_23 = 256'h0, INIT_24 = 256'h0, INIT_25 = 256'h0, INIT_26 = 256'h0, INIT_27 = 256'h0, INIT_28 = 256'h0, INIT_29 = 256'h0, INIT_2A = 256'h0, INIT_2B = 256'h0, INIT_2C = 256'h0, INIT_2D = 256'h0, INIT_2E = 256'h0, INIT_2F = 256'h0, INIT_30 = 256'h0, INIT_31 = 256'h0, INIT_32 = 256'h0, INIT_33 = 256'h0, INIT_34 = 256'h0, INIT_35 = 256'h0, INIT_36 = 256'h0, INIT_37 = 256'h0, INIT_38 = 256'h0, INIT_39 = 256'h0, INIT_3A = 256'h0, INIT_3B = 256'h0, INIT_3C = 256'h0, INIT_3D = 256'h0, INIT_3E = 256'h0, INIT_3F = 256'h0, INIT_40 = 256'h0, INIT_41 = 256'h0, INIT_42 = 256'h0, INIT_43 = 256'h0, INIT_44 = 256'h0, INIT_45 = 256'h0, INIT_46 = 256'h0, INIT_47 = 256'h0, INIT_48 = 256'h0, INIT_49 = 256'h0, INIT_4A = 256'h0, INIT_4B = 256'h0, INIT_4C = 256'h0, INIT_4D = 256'h0, INIT_4E = 256'h0, INIT_4F = 256'h0, INIT_50 = 256'h0, INIT_51 = 256'h0, INIT_52 = 256'h0, INIT_53 = 256'h0, INIT_54 = 256'h0, INIT_55 = 256'h0, INIT_56 = 256'h0, INIT_57 = 256'h0, INIT_58 = 256'h0, INIT_59 = 256'h0, INIT_5A = 256'h0, INIT_5B = 256'h0, INIT_5C = 256'h0, INIT_5D = 256'h0, INIT_5E = 256'h0, INIT_5F = 256'h0, INIT_60 = 256'h0, INIT_61 = 256'h0, INIT_62 = 256'h0, INIT_63 = 256'h0, INIT_64 = 256'h0, INIT_65 = 256'h0, INIT_66 = 256'h0, INIT_67 = 256'h0, INIT_68 = 256'h0, INIT_69 = 256'h0, INIT_6A = 256'h0, INIT_6B = 256'h0, INIT_6C = 256'h0, INIT_6D = 256'h0, INIT_6E = 256'h0, INIT_6F = 256'h0, INIT_70 = 256'h0, INIT_71 = 256'h0, INIT_72 = 256'h0, INIT_73 = 256'h0, INIT_74 = 256'h0, INIT_75 = 256'h0, INIT_76 = 256'h0, INIT_77 = 256'h0, INIT_78 = 256'h0, INIT_79 = 256'h0, INIT_7A = 256'h0, INIT_7B = 256'h0, INIT_7C = 256'h0, INIT_7D = 256'h0, INIT_7E = 256'h0, INIT_7F = 256'h0,
  parameter [255:0] INITP_00 = 256'h0, INITP_01 = 256'h0, INITP_02 = 256'h0, INITP_03 = 256'h0, INITP_04 = 256'h0, INITP_05 = 256'h0, INITP_06 = 256'h0, INITP_07 = 256'h0, INITP_08 = 256'h0, INITP_09 = 256'h0, INITP_0A = 256'h0, INITP_0B = 256'h0, INITP_0C = 256'h0, INITP_0D = 256'h0, INITP_0E = 256'h0, INITP_0F = 256'h0,
  parameter [35:0] INIT_A = 0, INIT_B = 0, SRVAL_A = 0, SRVAL_B = 0,
  parameter integer DOA_REG = 1, DOB_REG = 1, READ_WIDTH_A = 0, READ_WIDTH_B = 0, WRITE_WIDTH_A = 0, WRITE_WIDTH_B = 0,
  parameter CASCADE_ORDER_A = "NONE", CASCADE_ORDER_B = "NONE", CLOCK_DOMAINS = "INDEPENDENT", ENADDRENA = "FALSE", ENADDRENB = "FALSE",
  parameter EN_ECC_PIPE = "FALSE", EN_ECC_READ = "FALSE", EN_ECC_WRITE = "FALSE", RDADDRCHANGEA = "FALSE", RDADDRCHANGEB = "FALSE",
  parameter RSTREG_PRIORITY_A = "RSTREG", RSTREG_PRIORITY_B = "RSTREG", SIM_COLLISION_CHECK = "ALL", SLEEP_ASYNC = "FALSE", INIT_FILE = "NONE",
  parameter WRITE_MODE_A = "NO_CHANGE", WRITE_MODE_B = "NO_CHANGE",
  parameter [0:0] IS_CLKARDCLK_INVERTED = 0, IS_CLKBWRCLK_INVERTED = 0, IS_ENARDEN_INVERTED = 0, IS_ENBWREN_INVERTED = 0,
                  IS_RSTRAMARSTRAM_INVERTED = 0, IS_RSTRAMB_INVERTED = 0, IS_RSTREGARSTREG_INVERTED = 0, IS_RSTREGB_INVERTED = 0
) (
  output [31:0] DOUTADOUT, DOUTBDOUT, CASDOUTA, CASDOUTB, output [3:0] DOUTPADOUTP, DOUTPBDOUTP, CASDOUTPA, CASDOUTPB,
  output CASOUTDBITERR, CASOUTSBITERR, DBITERR, SBITERR, output [7:0] ECCPARITY, output [8:0] RDADDRECC,
  input [14:0] ADDRARDADDR, ADDRBWRADDR, input [31:0] DINADIN, DINBDIN, CASDINA, CASDINB, input [3:0] DINPADINP, DINPBDINP, CASDINPA, CASDINPB,
  input [3:0] WEA, input [7:0] WEBWE,
  input CLKARDCLK, CLKBWRCLK, ENARDEN, ENBWREN, RSTRAMARSTRAM, RSTRAMB, RSTREGARSTREG, RSTREGB, REGCEAREGCE, REGCEB, SLEEP, ADDRENA, ADDRENB,
  input CASDIMUXA, CASDIMUXB, CASDOMUXA, CASDOMUXB, CASDOMUXEN_A, CASDOMUXEN_B, CASINDBITERR, CASINSBITERR,
  input CASOREGIMUXA, CASOREGIMUXB, CASOREGIMUXEN_A, CASOREGIMUXEN_B, ECCPIPECE, INJECTDBITERR, INJECTSBITERR
);
  localparam WIDE = 72;
  reg [63:0] mem [0:511];  reg [7:0] memp [0:511];
  localparam [32767:0] D0 = {INIT_7F, INIT_7E, INIT_7D, INIT_7C, INIT_7B, INIT_7A, INIT_79, INIT_78, INIT_77, INIT_76, INIT_75, INIT_74, INIT_73, INIT_72, INIT_71, INIT_70, INIT_6F, INIT_6E, INIT_6D, INIT_6C, INIT_6B, INIT_6A, INIT_69, INIT_68, INIT_67, INIT_66, INIT_65, INIT_64, INIT_63, INIT_62, INIT_61, INIT_60, INIT_5F, INIT_5E, INIT_5D, INIT_5C, INIT_5B, INIT_5A, INIT_59, INIT_58, INIT_57, INIT_56, INIT_55, INIT_54, INIT_53, INIT_52, INIT_51, INIT_50, INIT_4F, INIT_4E, INIT_4D, INIT_4C, INIT_4B, INIT_4A, INIT_49, INIT_48, INIT_47, INIT_46, INIT_45, INIT_44, INIT_43, INIT_42, INIT_41, INIT_40, INIT_3F, INIT_3E, INIT_3D, INIT_3C, INIT_3B, INIT_3A, INIT_39, INIT_38, INIT_37, INIT_36, INIT_35, INIT_34, INIT_33, INIT_32, INIT_31, INIT_30, INIT_2F, INIT_2E, INIT_2D, INIT_2C, INIT_2B, INIT_2A, INIT_29, INIT_28, INIT_27, INIT_26, INIT_25, INIT_24, INIT_23, INIT_22, INIT_21, INIT_20, INIT_1F, INIT_1E, INIT_1D, INIT_1C, INIT_1B, INIT_1A, INIT_19, INIT_18, INIT_17, INIT_16, INIT_15, INIT_14, INIT_13, INIT_12, INIT_11, INIT_10, INIT_0F, INIT_0E, INIT_0D, INIT_0C, INIT_0B, INIT_0A, INIT_09, INIT_08, INIT_07, INIT_06, INIT_05, INIT_04, INIT_03, INIT_02, INIT_01, INIT_00};  localparam [4095:0] P0 = {INITP_0F, INITP_0E, INITP_0D, INITP_0C, INITP_0B, INITP_0A, INITP_09, INITP_08, INITP_07, INITP_06, INITP_05, INITP_04, INITP_03, INITP_02, INITP_01, INITP_00};
  // number of data bits for a port width: 1, 2, 4, 9, 18, 36, 72
  function automatic integer bitsOf(input integer w); bitsOf = w >= 9 ? w/9*8 : w; endfunction
  function automatic [63:0] ones(input integer n); ones = n >= 64 ? {64{1'b1}} : (64'd1 << n) - 1; endfunction
  function automatic [5:0] offs(input [14:0] a, input integer w); offs = a[5:0] & ~6'(bitsOf(w)-1); endfunction
  integer i;
  // the constants cost Verilator much memory, so they are used only if a memory has contents
  generate if (D0 != 0 || P0 != 0) begin : filled
    initial for (i = 0; i < 512; i = i + 1) begin mem[i] = D0[i*64 +: 64]; memp[i] = P0[i*8 +: 8]; end
  end else begin : empty
    initial for (i = 0; i < 512; i = i + 1) begin mem[i] = 0; memp[i] = 0; end
  end endgenerate
  initial begin
    if (CASCADE_ORDER_A != "NONE" || CASCADE_ORDER_B != "NONE" || EN_ECC_READ != "FALSE" || EN_ECC_WRITE != "FALSE" || DOA_REG != 0 || DOB_REG != 0
        || ENADDRENA != "FALSE" || ENADDRENB != "FALSE" || RDADDRCHANGEA != "FALSE" || RDADDRCHANGEB != "FALSE" || IS_CLKARDCLK_INVERTED || IS_CLKBWRCLK_INVERTED
        || IS_ENARDEN_INVERTED || IS_ENBWREN_INVERTED || IS_RSTRAMARSTRAM_INVERTED || IS_RSTRAMB_INVERTED)
      begin $display("GATE_FAIL %m: mode not supported by gate_models.v"); $finish; end
  end
  reg [63:0] qa = 0, qb = 0;  reg [7:0] pa = 0, pb = 0;
  initial if (INIT_A != 0 || INIT_B != 0) begin $display("GATE_FAIL %m: INIT_A/B not supported"); $finish; end
  // write data, moved to its place in the 64 bit word, with a mask
  wire [63:0] da = WRITE_WIDTH_A == WIDE ? {DINBDIN, DINADIN} : 64'(DINADIN), db = WRITE_WIDTH_B == WIDE ? {DINBDIN, DINADIN} : 64'(DINBDIN);
  wire [7:0] dpa = 8'(DINPADINP), dpb = WRITE_WIDTH_B == WIDE ? {DINPBDINP, DINPADINP} : 8'(DINPBDINP);
  wire [5:0] wao = offs(ADDRARDADDR, WRITE_WIDTH_A), wbo = offs(ADDRBWRADDR, WRITE_WIDTH_B);
  wire [5:0] rao = offs(ADDRARDADDR, READ_WIDTH_A), rbo = offs(ADDRBWRADDR, READ_WIDTH_B);
  wire [8:0] aa = ADDRARDADDR[14:6], ab = ADDRBWRADDR[14:6];
  reg [63:0] ma, mb;  reg [7:0] ba, bb;  integer k;
  always @* begin
    ba = WRITE_WIDTH_A == 0 ? 0 : 8'(WEA) & 8'(ones((bitsOf(WRITE_WIDTH_A)+7)/8));
    bb = WRITE_WIDTH_B == 0 ? 0 : 8'(WEBWE) & 8'(ones((bitsOf(WRITE_WIDTH_B)+7)/8));
    for (k = 0; k < 8; k = k + 1) begin ma[k*8 +: 8] = {8{ba[k]}}; mb[k*8 +: 8] = {8{bb[k]}}; end
    ma = (ma & ones(bitsOf(WRITE_WIDTH_A))) << wao;  mb = (mb & ones(bitsOf(WRITE_WIDTH_B))) << wbo;
  end
  wire [63:0] na = (mem[aa] & ~ma) | ((da << wao) & ma), nb = (mem[ab] & ~mb) | ((db << wbo) & mb);
  wire [7:0] pma = ba << wao[5:3], pmb = bb << wbo[5:3];
  wire [7:0] npa = (memp[aa] & ~pma) | ((dpa << wao[5:3]) & pma), npb = (memp[ab] & ~pmb) | ((dpb << wbo[5:3]) & pmb);
  always @(posedge CLKARDCLK) if (ENARDEN) begin
    if (ba != 0) begin mem[aa] <= na; if (WRITE_WIDTH_A >= 9) memp[aa] <= npa; end
    if (RSTRAMARSTRAM) begin qa <= 64'(SRVAL_A[31:0]); pa <= 8'(SRVAL_A[35:32]); end
    else if (ba == 0 || WRITE_MODE_A == "READ_FIRST") begin qa <= mem[aa] >> rao; pa <= memp[aa] >> rao[5:3]; end
    else if (WRITE_MODE_A == "WRITE_FIRST") begin qa <= na >> rao; pa <= npa >> rao[5:3]; end
  end
  always @(posedge CLKBWRCLK) if (ENBWREN) begin
    if (bb != 0) begin mem[ab] <= nb; if (WRITE_WIDTH_B >= 9) memp[ab] <= npb; end
    if (RSTRAMB) begin qb <= 64'(SRVAL_B[31:0]); pb <= 8'(SRVAL_B[35:32]); end
    else if (bb == 0 || WRITE_MODE_B == "READ_FIRST") begin qb <= mem[ab] >> rbo; pb <= memp[ab] >> rbo[5:3]; end
    else if (WRITE_MODE_B == "WRITE_FIRST") begin qb <= nb >> rbo; pb <= npb >> rbo[5:3]; end
  end
  assign DOUTADOUT = 32'(qa & ones(bitsOf(READ_WIDTH_A)));  assign DOUTPADOUTP = 4'(pa);
  assign DOUTBDOUT = READ_WIDTH_A == WIDE ? qa[63:32] : 32'(qb & ones(bitsOf(READ_WIDTH_B)));
  assign DOUTPBDOUTP = READ_WIDTH_A == WIDE ? pa[7:4] : 4'(pb);
endmodule
module RAMB18E2 #(
  parameter [255:0] INIT_00 = 256'h0, INIT_01 = 256'h0, INIT_02 = 256'h0, INIT_03 = 256'h0, INIT_04 = 256'h0, INIT_05 = 256'h0, INIT_06 = 256'h0, INIT_07 = 256'h0, INIT_08 = 256'h0, INIT_09 = 256'h0, INIT_0A = 256'h0, INIT_0B = 256'h0, INIT_0C = 256'h0, INIT_0D = 256'h0, INIT_0E = 256'h0, INIT_0F = 256'h0, INIT_10 = 256'h0, INIT_11 = 256'h0, INIT_12 = 256'h0, INIT_13 = 256'h0, INIT_14 = 256'h0, INIT_15 = 256'h0, INIT_16 = 256'h0, INIT_17 = 256'h0, INIT_18 = 256'h0, INIT_19 = 256'h0, INIT_1A = 256'h0, INIT_1B = 256'h0, INIT_1C = 256'h0, INIT_1D = 256'h0, INIT_1E = 256'h0, INIT_1F = 256'h0, INIT_20 = 256'h0, INIT_21 = 256'h0, INIT_22 = 256'h0, INIT_23 = 256'h0, INIT_24 = 256'h0, INIT_25 = 256'h0, INIT_26 = 256'h0, INIT_27 = 256'h0, INIT_28 = 256'h0, INIT_29 = 256'h0, INIT_2A = 256'h0, INIT_2B = 256'h0, INIT_2C = 256'h0, INIT_2D = 256'h0, INIT_2E = 256'h0, INIT_2F = 256'h0, INIT_30 = 256'h0, INIT_31 = 256'h0, INIT_32 = 256'h0, INIT_33 = 256'h0, INIT_34 = 256'h0, INIT_35 = 256'h0, INIT_36 = 256'h0, INIT_37 = 256'h0, INIT_38 = 256'h0, INIT_39 = 256'h0, INIT_3A = 256'h0, INIT_3B = 256'h0, INIT_3C = 256'h0, INIT_3D = 256'h0, INIT_3E = 256'h0, INIT_3F = 256'h0,
  parameter [255:0] INITP_00 = 256'h0, INITP_01 = 256'h0, INITP_02 = 256'h0, INITP_03 = 256'h0, INITP_04 = 256'h0, INITP_05 = 256'h0, INITP_06 = 256'h0, INITP_07 = 256'h0,
  parameter [17:0] INIT_A = 0, INIT_B = 0, SRVAL_A = 0, SRVAL_B = 0,
  parameter integer DOA_REG = 1, DOB_REG = 1, READ_WIDTH_A = 0, READ_WIDTH_B = 0, WRITE_WIDTH_A = 0, WRITE_WIDTH_B = 0,
  parameter CASCADE_ORDER_A = "NONE", CASCADE_ORDER_B = "NONE", CLOCK_DOMAINS = "INDEPENDENT", ENADDRENA = "FALSE", ENADDRENB = "FALSE",
  parameter EN_ECC_PIPE = "FALSE", EN_ECC_READ = "FALSE", EN_ECC_WRITE = "FALSE", RDADDRCHANGEA = "FALSE", RDADDRCHANGEB = "FALSE",
  parameter RSTREG_PRIORITY_A = "RSTREG", RSTREG_PRIORITY_B = "RSTREG", SIM_COLLISION_CHECK = "ALL", SLEEP_ASYNC = "FALSE", INIT_FILE = "NONE",
  parameter WRITE_MODE_A = "NO_CHANGE", WRITE_MODE_B = "NO_CHANGE",
  parameter [0:0] IS_CLKARDCLK_INVERTED = 0, IS_CLKBWRCLK_INVERTED = 0, IS_ENARDEN_INVERTED = 0, IS_ENBWREN_INVERTED = 0,
                  IS_RSTRAMARSTRAM_INVERTED = 0, IS_RSTRAMB_INVERTED = 0, IS_RSTREGARSTREG_INVERTED = 0, IS_RSTREGB_INVERTED = 0
) (
  output [15:0] DOUTADOUT, DOUTBDOUT, CASDOUTA, CASDOUTB, output [1:0] DOUTPADOUTP, DOUTPBDOUTP, CASDOUTPA, CASDOUTPB,
  output CASOUTDBITERR, CASOUTSBITERR, DBITERR, SBITERR, output [7:0] ECCPARITY, output [8:0] RDADDRECC,
  input [13:0] ADDRARDADDR, ADDRBWRADDR, input [15:0] DINADIN, DINBDIN, CASDINA, CASDINB, input [1:0] DINPADINP, DINPBDINP, CASDINPA, CASDINPB,
  input [1:0] WEA, input [3:0] WEBWE,
  input CLKARDCLK, CLKBWRCLK, ENARDEN, ENBWREN, RSTRAMARSTRAM, RSTRAMB, RSTREGARSTREG, RSTREGB, REGCEAREGCE, REGCEB, SLEEP, ADDRENA, ADDRENB,
  input CASDIMUXA, CASDIMUXB, CASDOMUXA, CASDOMUXB, CASDOMUXEN_A, CASDOMUXEN_B, CASINDBITERR, CASINSBITERR,
  input CASOREGIMUXA, CASOREGIMUXB, CASOREGIMUXEN_A, CASOREGIMUXEN_B, ECCPIPECE, INJECTDBITERR, INJECTSBITERR
);
  localparam WIDE = 36;
  reg [31:0] mem [0:511];  reg [3:0] memp [0:511];
  localparam [16383:0] D0 = {INIT_3F, INIT_3E, INIT_3D, INIT_3C, INIT_3B, INIT_3A, INIT_39, INIT_38, INIT_37, INIT_36, INIT_35, INIT_34, INIT_33, INIT_32, INIT_31, INIT_30, INIT_2F, INIT_2E, INIT_2D, INIT_2C, INIT_2B, INIT_2A, INIT_29, INIT_28, INIT_27, INIT_26, INIT_25, INIT_24, INIT_23, INIT_22, INIT_21, INIT_20, INIT_1F, INIT_1E, INIT_1D, INIT_1C, INIT_1B, INIT_1A, INIT_19, INIT_18, INIT_17, INIT_16, INIT_15, INIT_14, INIT_13, INIT_12, INIT_11, INIT_10, INIT_0F, INIT_0E, INIT_0D, INIT_0C, INIT_0B, INIT_0A, INIT_09, INIT_08, INIT_07, INIT_06, INIT_05, INIT_04, INIT_03, INIT_02, INIT_01, INIT_00};  localparam [2047:0] P0 = {INITP_07, INITP_06, INITP_05, INITP_04, INITP_03, INITP_02, INITP_01, INITP_00};
  // number of data bits for a port width: 1, 2, 4, 9, 18, 36, 72
  function automatic integer bitsOf(input integer w); bitsOf = w >= 9 ? w/9*8 : w; endfunction
  function automatic [31:0] ones(input integer n); ones = n >= 32 ? {32{1'b1}} : (32'd1 << n) - 1; endfunction
  function automatic [4:0] offs(input [13:0] a, input integer w); offs = a[4:0] & ~5'(bitsOf(w)-1); endfunction
  integer i;
  // the constants cost Verilator much memory, so they are used only if a memory has contents
  generate if (D0 != 0 || P0 != 0) begin : filled
    initial for (i = 0; i < 512; i = i + 1) begin mem[i] = D0[i*32 +: 32]; memp[i] = P0[i*4 +: 4]; end
  end else begin : empty
    initial for (i = 0; i < 512; i = i + 1) begin mem[i] = 0; memp[i] = 0; end
  end endgenerate
  initial begin
    if (CASCADE_ORDER_A != "NONE" || CASCADE_ORDER_B != "NONE" || EN_ECC_READ != "FALSE" || EN_ECC_WRITE != "FALSE" || DOA_REG != 0 || DOB_REG != 0
        || ENADDRENA != "FALSE" || ENADDRENB != "FALSE" || RDADDRCHANGEA != "FALSE" || RDADDRCHANGEB != "FALSE" || IS_CLKARDCLK_INVERTED || IS_CLKBWRCLK_INVERTED
        || IS_ENARDEN_INVERTED || IS_ENBWREN_INVERTED || IS_RSTRAMARSTRAM_INVERTED || IS_RSTRAMB_INVERTED)
      begin $display("GATE_FAIL %m: mode not supported by gate_models.v"); $finish; end
  end
  reg [31:0] qa = 0, qb = 0;  reg [3:0] pa = 0, pb = 0;
  initial if (INIT_A != 0 || INIT_B != 0) begin $display("GATE_FAIL %m: INIT_A/B not supported"); $finish; end
  // write data, moved to its place in the 32 bit word, with a mask
  wire [31:0] da = WRITE_WIDTH_A == WIDE ? {DINBDIN, DINADIN} : 32'(DINADIN), db = WRITE_WIDTH_B == WIDE ? {DINBDIN, DINADIN} : 32'(DINBDIN);
  wire [3:0] dpa = 4'(DINPADINP), dpb = WRITE_WIDTH_B == WIDE ? {DINPBDINP, DINPADINP} : 4'(DINPBDINP);
  wire [4:0] wao = offs(ADDRARDADDR, WRITE_WIDTH_A), wbo = offs(ADDRBWRADDR, WRITE_WIDTH_B);
  wire [4:0] rao = offs(ADDRARDADDR, READ_WIDTH_A), rbo = offs(ADDRBWRADDR, READ_WIDTH_B);
  wire [8:0] aa = ADDRARDADDR[13:5], ab = ADDRBWRADDR[13:5];
  reg [31:0] ma, mb;  reg [3:0] ba, bb;  integer k;
  always @* begin
    ba = WRITE_WIDTH_A == 0 ? 0 : 4'(WEA) & 4'(ones((bitsOf(WRITE_WIDTH_A)+7)/8));
    bb = WRITE_WIDTH_B == 0 ? 0 : 4'(WEBWE) & 4'(ones((bitsOf(WRITE_WIDTH_B)+7)/8));
    for (k = 0; k < 4; k = k + 1) begin ma[k*8 +: 8] = {8{ba[k]}}; mb[k*8 +: 8] = {8{bb[k]}}; end
    ma = (ma & ones(bitsOf(WRITE_WIDTH_A))) << wao;  mb = (mb & ones(bitsOf(WRITE_WIDTH_B))) << wbo;
  end
  wire [31:0] na = (mem[aa] & ~ma) | ((da << wao) & ma), nb = (mem[ab] & ~mb) | ((db << wbo) & mb);
  wire [3:0] pma = ba << wao[4:3], pmb = bb << wbo[4:3];
  wire [3:0] npa = (memp[aa] & ~pma) | ((dpa << wao[4:3]) & pma), npb = (memp[ab] & ~pmb) | ((dpb << wbo[4:3]) & pmb);
  always @(posedge CLKARDCLK) if (ENARDEN) begin
    if (ba != 0) begin mem[aa] <= na; if (WRITE_WIDTH_A >= 9) memp[aa] <= npa; end
    if (RSTRAMARSTRAM) begin qa <= 32'(SRVAL_A[15:0]); pa <= 4'(SRVAL_A[17:16]); end
    else if (ba == 0 || WRITE_MODE_A == "READ_FIRST") begin qa <= mem[aa] >> rao; pa <= memp[aa] >> rao[4:3]; end
    else if (WRITE_MODE_A == "WRITE_FIRST") begin qa <= na >> rao; pa <= npa >> rao[4:3]; end
  end
  always @(posedge CLKBWRCLK) if (ENBWREN) begin
    if (bb != 0) begin mem[ab] <= nb; if (WRITE_WIDTH_B >= 9) memp[ab] <= npb; end
    if (RSTRAMB) begin qb <= 32'(SRVAL_B[15:0]); pb <= 4'(SRVAL_B[17:16]); end
    else if (bb == 0 || WRITE_MODE_B == "READ_FIRST") begin qb <= mem[ab] >> rbo; pb <= memp[ab] >> rbo[4:3]; end
    else if (WRITE_MODE_B == "WRITE_FIRST") begin qb <= nb >> rbo; pb <= npb >> rbo[4:3]; end
  end
  assign DOUTADOUT = 16'(qa & ones(bitsOf(READ_WIDTH_A)));  assign DOUTPADOUTP = 2'(pa);
  assign DOUTBDOUT = READ_WIDTH_A == WIDE ? qa[31:16] : 16'(qb & ones(bitsOf(READ_WIDTH_B)));
  assign DOUTPBDOUTP = READ_WIDTH_A == WIDE ? pa[3:2] : 2'(pb);
endmodule
