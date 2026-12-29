// Generated Verilog of polar_raterecover_hdl, polar_decoder_setup_hdl and polar_decoder_hdl wired together.
// The setup core starts first. Its done starts rate recovery and decoder, which then run without any stall.
// Vectors come from test/tPolarDecoderSetupHdl.m. A soft value without a valid row or a ready decoder is an error.
`timescale 1ns/1ns
module tb;
  parameter CASES = 1;
  reg clk = 0, reset = 1, setup = 0, go = 0;
  reg [15:0] cfg [0:6*CASES-1];                       // K, E, uplink, crc_sel, rnti, keep the rows of the last block
  reg [15:0] k = 0, e = 0, rnti = 0;
  reg nmax10 = 0;
  reg [1:0] sel = 0;
  reg bits [0:1048575];
  reg signed [5:0] sv [0:1048575];
  integer s, o, t, i = 0, bi = 0, si = 0, bad = 0, drops = 0;
  wire idleS, idleR, idleD, done, err, rr, rv, pv, dr, db, dv, dl, ok;
  wire signed [5:0] rl;
  wire [7:0] n;
  wire [1:0] kind;
  wire [9:0] pos;
  wire iv = i < e && !go;
  polar_decoder_setup_hdl set(.clk, .reset, .clk_enable(1'b1), .start(setup), .k, .e, .nmax10, .next(rv), .ce_out(),
    .idle(idleS), .done, .err, .n, .out_kind(kind), .out_pos(pos), .out_valid(pv), .out_last());
  polar_raterecover_hdl rec(.clk, .reset, .clk_enable(1'b1), .start(go), .k, .e, .nmax10, .ibil(nmax10),
    .in_soft(sv[si+i]), .in_valid(iv), .ce_out(), .idle(idleR), .in_ready(rr), .out_soft(rl), .out_valid(rv), .out_last());
  polar_decoder_hdl dec(.clk, .reset, .clk_enable(1'b1), .start(go), .n, .k, .crc_sel(sel), .rnti, .in_llr(rl),
    .in_kind(kind), .in_pos(pos), .in_valid(rv), .ce_out(), .idle(idleD), .in_ready(dr), .out_bit(db), .out_valid(dv),
    .out_last(dl), .crc_ok(ok));
  reg take;
  task tick; begin #5 clk = 1; #5 clk = 0; #1; end endtask
  initial begin
    $readmemh("cfg.hex", cfg); $readmemh("bits.hex", bits); $readmemh("soft.hex", sv);
    repeat (3) tick;
    reset = 0;
    for (s = 0; s < CASES; s = s + 1) begin
      e = 0; i = 0;                                   // no input while the setup core works
      k = cfg[6*s]; nmax10 = cfg[6*s+2][0]; sel = cfg[6*s+3][1:0]; rnti = cfg[6*s+4];
      if (!cfg[6*s+5][0]) begin
        e = cfg[6*s+1]; i = e; setup = 1; tick; setup = 0;
        for (t = 0; t < 4000 && !done; t = t + 1) tick;
        if (!done || err) begin bad = bad + 1; $display("case %0d: done=%b err=%b", s, done, err); end
      end
      e = cfg[6*s+1]; i = 0; go = 1; #1;
      if (!idleR || !idleD || !pv) begin bad = bad + 1; $display("case %0d: not idle", s); end
      tick; go = 0; #1;
      o = 0; t = 0;
      while (o < k && t < 100000) begin
        take = iv && rr;
        if (rv && (!dr || !pv)) drops = drops + 1;
        if (dv) begin
          if (db !== bits[bi+o] || !ok || dl !== (o == k-1)) bad = bad + 1;
          o = o + 1;
        end
        tick; t = t + 1;
        if (take) i = i + 1;
        #1;
      end
      if (o != k) begin bad = bad + 1; $display("case %0d: timeout, %0d bits", s, o); end
      bi = bi + k; si = si + e; i = 0; e = 0;
      repeat (3) tick;
    end
    if (bad == 0 && drops == 0) $display("CHAIN_PASS %0d blocks, %0d noisy soft values", CASES, si);
    else $display("CHAIN_FAIL bad=%0d drops=%0d", bad, drops);
    $finish;
  end
endmodule
