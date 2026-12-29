// Generated Verilog cores wired output to input: encoder, rate matching, noisy channel, rate recovery, decoder.
// POLAR=0: LDPC cores, POLAR=1: polar cores. All four cores get start in the same cycle.
// Vectors come from test/tChainRtl.m. A bit that arrives while the next core is not ready counts as an error.
`timescale 1ns/1ns
module tb;
  parameter CASES = 1, POLAR = 0;
  reg clk = 0, reset = 1, start = 0;
  reg [31:0] cfg [0:12*CASES-1];
  reg [31:0] c [0:11];
  reg bits [0:1048575];
  reg signed [7:0] noise [0:1048575];
  reg [11:0] role [0:1048575];                       // polar decoder: {in_pos, in_kind} for every soft value
  integer s, k, i, o, t, bi = 0, ni = 0, ri = 0, bad = 0, drops = 0;
  wire [3:0] idle;
  wire er, mr, rr, dr, eb, ev, mb, mv, rv, db, dv, dl, ok;
  wire signed [5:0] rl;
  wire iv = !start && i < c[0];
  wire ib = bits[bi+i];
  wire signed [15:0] y = (mb ? -$signed(c[1][15:0]) : $signed(c[1][15:0])) + noise[ni];
  wire signed [5:0] ys = y > 31 ? 6'sd31 : y < -31 ? -6'sd31 : y[5:0];
  generate if (POLAR) begin
    polar_encoder_hdl enc(.clk, .reset, .clk_enable(1'b1), .start, .k(c[0][15:0]), .e(c[2][15:0]), .nmax10(c[3][0]),
      .in_bit(ib), .in_valid(iv), .ce_out(), .idle(idle[0]), .in_ready(er), .out_bit(eb), .out_valid(ev), .out_last());
    polar_ratematch_hdl mat(.clk, .reset, .clk_enable(1'b1), .start, .k(c[0][15:0]), .e(c[2][15:0]), .nmax10(c[3][0]),
      .ibil(c[3][0]), .in_bit(eb), .in_valid(ev), .ce_out(), .idle(idle[1]), .in_ready(mr), .out_bit(mb),
      .out_valid(mv), .out_last());
    polar_raterecover_hdl rec(.clk, .reset, .clk_enable(1'b1), .start, .k(c[0][15:0]), .e(c[2][15:0]),
      .nmax10(c[3][0]), .ibil(c[3][0]), .in_soft(ys), .in_valid(mv), .ce_out(), .idle(idle[2]), .in_ready(rr),
      .out_soft(rl), .out_valid(rv), .out_last());
    polar_decoder_hdl dec(.clk, .reset, .clk_enable(1'b1), .start, .n(c[4][7:0]), .k(c[0][15:0]), .crc_sel(c[5][1:0]),
      .rnti(c[6][15:0]), .in_llr(rl), .in_kind(role[ri][1:0]), .in_pos(role[ri][11:2]), .in_valid(rv), .ce_out(),
      .idle(idle[3]), .in_ready(dr), .out_bit(db), .out_valid(dv), .out_last(dl), .crc_ok(ok));
  end else begin
    ldpc_encoder_hdl enc(.clk, .reset, .clk_enable(1'b1), .start, .bg2(c[2][0]), .zc(c[3][15:0]),
      .in_bit(ib), .in_valid(iv), .ce_out(), .idle(idle[0]), .in_ready(er), .out_bit(eb), .out_valid(ev), .out_last());
    ldpc_ratematch_hdl mat(.clk, .reset, .clk_enable(1'b1), .start, .n(c[4][15:0]), .fs(c[5][15:0]), .fe(c[6][15:0]),
      .nn(c[7][15:0]), .first(c[8][15:0]), .step(c[9][15:0]), .qm(c[10][7:0]), .e(c[11]), .in_bit(eb), .in_valid(ev),
      .ce_out(), .idle(idle[1]), .in_ready(mr), .out_bit(mb), .out_valid(mv), .out_last());
    ldpc_raterecover_hdl rec(.clk, .reset, .clk_enable(1'b1), .start, .keep(1'b0), .n(c[4][15:0]), .fs(c[5][15:0]),
      .fe(c[6][15:0]), .nn(c[7][15:0]), .first(c[8][15:0]), .step(c[9][15:0]), .qm(c[10][7:0]), .e(c[11]), .llr(ys),
      .in_valid(mv), .ce_out(), .idle(idle[2]), .in_ready(rr), .out_llr(rl), .out_valid(rv), .out_last());
    ldpc_decoder_hdl dec(.clk, .reset, .clk_enable(1'b1), .start, .bg2(c[2][0]), .zc(c[3][15:0]), .max_iter(8'd15),
      .llr(rl), .in_valid(rv), .ce_out(), .idle(idle[3]), .in_ready(dr), .out_bit(db), .out_valid(dv), .out_last(dl),
      .parity_ok(ok), .iters());
  end endgenerate
  reg takeIn, sentM, sentR;
  initial begin
    $readmemh("cfg.hex", cfg); $readmemh("bits.hex", bits); $readmemh("noise.hex", noise); $readmemh("role.hex", role);
    for (k = 0; k < 12; k = k + 1) c[k] = 0;
    i = 0;
    repeat (3) begin #5 clk = 1; #5 clk = 0; end
    reset = 0;
    for (s = 0; s < CASES; s = s + 1) begin
      for (k = 0; k < 12; k = k + 1) c[k] = cfg[12*s+k];
      i = 0; o = 0; t = 0; start = 1;
      #1 if (idle != 4'hf) begin bad = bad + 1; $display("case %0d: idle=%b", s, idle); end
      while (o < c[0] && t < 1000000) begin
        #4;
        takeIn = iv && er; sentM = mv; sentR = rv;
        if ((ev && !mr) || (mv && !rr) || (rv && !dr)) drops = drops + 1;
        if (dv) begin
          if (db !== bits[bi+o] || !ok || dl !== (o == c[0]-1)) bad = bad + 1;
          o = o + 1;
        end
        clk = 1; #5 clk = 0;
        start = 0; t = t + 1;
        if (takeIn) i = i + 1;
        if (sentM) ni = ni + 1;
        if (sentR) ri = ri + 1;
        #1;
      end
      if (o != c[0]) begin bad = bad + 1; $display("case %0d: timeout, %0d bits", s, o); end
      bi = bi + c[0]; i = 0; c[0] = 0;
      repeat (3) begin #5 clk = 1; #5 clk = 0; end
    end
    if (bad == 0 && drops == 0) $display("CHAIN_PASS %0d blocks, %0d noisy soft values", CASES, ni);
    else $display("CHAIN_FAIL bad=%0d drops=%0d", bad, drops);
    $finish;
  end
endmodule
