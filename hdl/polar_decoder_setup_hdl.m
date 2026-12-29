function [idle, done, err, n, out_kind, out_pos, out_valid, out_last] = polar_decoder_setup_hdl(start, k, e, nmax10, next)
%polar_decoder_setup_hdl Ports n, in_kind and in_pos of polar_decoder_hdl from K and E (TS 38.212 clause 5.3.1)
%   start    : with idle=1, samples k (K, bits including CRC), e (E, rate matching output length of this
%              code block) and nmax10 (1: uplink UCI, nmax = 10. 0: DCI, BCH, nmax = 9, K <= 164)
%   done     : high for one cycle when n, err and the first row are valid, at most 3090 cycles after start
%   err      : valid with done, holds until the next start. 1: K = 0, K + nPC > E, K > 164 for the downlink,
%              or too few positions are left after rate matching. No rows follow
%   n        : log2 N, 5..10
%   out_kind : role of u_i: 0 frozen, 1 information, 2 parity check
%   out_pos  : index of the output bit that u_i carries, 0 for the other roles
%   next     : takes the row, i = i+1 in the next cycle. Connect it to out_valid of polar_raterecover_hdl
%   out_valid: rows are ready. out_last marks u_{N-1}, after it the stream starts again at u_0: more blocks
%              with the same k, e and nmax10 need no new start
%   idle     : also high while the rows are ready. A start then replaces them, so give it after the last row
%   Bit-exact model: src/polarDecodeConfig38212.m
%#codegen
IDLE = uint8(0); SETUP = uint8(1); MARK = uint8(2); SCAN = uint8(3); WAIT = uint8(4); POS = uint8(5); READY = uint8(6);
FROZEN = fi(0,0,2,0,hdlfimath); INFO = fi(1,0,2,0,hdlfimath); PC = fi(2,0,2,0,hdlfimath); FREE = fi(3,0,2,0,hdlfimath);
persistent st kr er n10 c tot nwm m bad dn ef ram wa wd wp we j1 f1 v1
persistent q1 vs1 q2 w2 vs2 cnt bw ba wm
persistent oram owa owd owe pa pv pc kw kk vt t1
if isempty(st)
    st = IDLE; kr = uint16(1); er = uint16(1); n10 = false; c = uint16(0);
    tot = uint16(0); nwm = uint16(0); m = uint16(0); bad = false; dn = false; ef = false;
    ram = hdl.RAM('RAMType','Simple dual port');
    wa = uint16(0); wd = FROZEN; wp = fi(0,0,10,0,hdlfimath); we = false; j1 = uint16(0); f1 = false; v1 = false;
    q1 = uint16(0); vs1 = false; q2 = uint16(0); w2 = uint8(0); vs2 = false;
    cnt = uint16(0); bw = uint8(15); ba = uint16(0); wm = false;
    oram = hdl.RAM('RAMType','Simple dual port');
    owa = fi(0,0,8,0,hdlfimath); owd = fi(0,0,8,0,hdlfimath); owe = false;
    pa = uint16(0); pv = false; pc = uint16(0); kw = uint16(0); kk = uint16(0); vt = false; t1 = uint16(0);
end
[lg, N, punct, short, off] = polarSetup(kr, er, n10);
idle = st == IDLE || st == READY;
done = dn;  err = ef;  n = lg;
out_valid = st == READY;  out_last = out_valid && c == N - 1;

% Row memory {kind, pos}, address = bit index i, and memory of the interleaver pattern pi(k)
ra = c;
if out_valid && next
    if out_last, ra = uint16(0); else, ra = c + 1; end
end
if st == SCAN, ra = q1; end
if st == POS && c >= N, ra = uint16(0); end        % first row
rq = ram(bitconcat(wd, wp), addr10(wa), we, addr10(ra));
tq = bitsliceget(rq, 12, 11);
out_kind = fi(0,0,2,0);  out_pos = fi(0,0,10,0);
if out_valid, out_kind(:) = tq;  out_pos(:) = bitsliceget(rq, 10, 1); end
isInfo = vt && tq == INFO;
if isInfo, kn = kk + 1; else, kn = kk; end
oq = oram(owd, owa, owe, fi(kn,0,8,0,hdlfimath));

% Last pass: number the information positions
we = false;  wp(:) = 0;
if vt
    we = true;  wa = t1;  wd = tq;
    if isInfo
        if n10, wp(:) = kk; else, wp(:) = oq; end
    elseif tq == FREE
        wd = FROZEN;
    end
end
kk = kn;
vt = st == POS && c < N;  t1 = c;

% Second pass: from the most reliable index down, take the first K+nPC free ones
if vs2 && q2 < N && tq == FREE && cnt < tot
    we = true;  wa = q2;
    if cnt >= kr + nwm, wd = PC; else, wd = INFO; end
    if cnt < kr && w2 < bw, bw = w2;  ba = q2; end  % minimum row weight, most reliable first
    cnt = cnt + 1;
elseif wm
    we = true;  wa = ba;  wd = PC;
end
wm = false;
vs2 = vs1;  q2 = q1;  w2 = ones10(q1);
vs1 = st == SCAN && c >= 2 && c < 1026;            % starts at 2: the first pass is still writing
q1 = polarSeqRom(bitand(1025 - c, uint16(1023)));

% First pass: mark every index as free or as useless after rate matching
if v1
    we = true;  wa = j1;
    if f1 || (punct && j1 < m), wd = FROZEN; else, wd = FREE; end
end
v1 = st == MARK;  j1 = polarSubblock(c, lg);
f1 = (punct && c < off) || (short && c >= er);
if bitshift(er,2) >= bitshift(N,1) + N             % E >= 3N/4
    m = bitshift(bitshift(N,1) + N + 3 - bitshift(er,1), -2);
else
    m = bitshift(bitshift(N,3) + N + 15 - bitshift(er,2), -4);
end

% Meanwhile: interleaver pattern of clause 5.3.1.1, the table entries >= 164-K in table order
owe = false;
if pv && pa >= uint16(164) - kr
    owe = true;  owa(:) = kw;  owd(:) = pa - (uint16(164) - kr);  kw = kw + 1;
end
pv = pc < 164;
pa = polarIlRom(bitand(pc, uint16(255)));
if pc < 167, pc = pc + 1; end

dn = false;
switch st
    case SETUP
        tot = kr;  nwm = uint16(0);
        if n10 && kr >= 18 && kr <= 25             % n_PC = 3, one by row weight if E-K+3 > 192
            tot = kr + 3;
            if er > kr + 189, nwm = uint16(1); end
        end
        bad = kr == 0 || tot > er || (~n10 && kr > 164);
        c = c + 1;
        if c == 5
            c = uint16(0);
            if bad, st = IDLE;  dn = true;  ef = true; else, st = MARK; end
        end
    case MARK
        c = c + 1;
        if c == N, st = SCAN;  c = uint16(0); end
    case SCAN
        c = c + 1;
        if cnt == tot || c == 1032
            st = WAIT;  c = uint16(0);  wm = nwm == 1;
            if cnt ~= tot, st = IDLE;  dn = true;  ef = true; end
        end
    case WAIT                                      % last writes of the second pass and of the pattern
        if c < 4, c = c + 1;
        elseif pc == 167, st = POS;  c = uint16(0);
        end
    case POS
        c = c + 1;
        if c == N + 3, st = READY;  dn = true;  c = uint16(0); end
    otherwise                                      % IDLE, READY
        c = ra;
        if start
            st = SETUP;  kr = k;  er = e;  n10 = nmax10;  c = uint16(0);  ef = false;
            cnt = uint16(0);  bw = uint8(15);  kk = uint16(0);  kw = uint16(0);  pc = uint16(0);
            pv = false;                            % the pattern pass of a refused start may still run
        end
end
end
function w = ones10(x)
w = uint8(0);
for i = 1:10
    w = w + uint8(bitget(x,i));
end
end
