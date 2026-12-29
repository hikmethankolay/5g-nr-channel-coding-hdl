function [idle, done, err, e_tot, e1, e2, out_valid, out_last, ...
    m, rvd_d, rvd_m, ack_d, ack_m, csi1_d, csi1_m, csi2_d, csi2_m] = pucch_setup_hdl( ...
    start, format, qm, n_symb, dmrs, n_prb, sf, two, a1, max_rate, next)
%pucch_setup_hdl Lengths and multiplexing of UCI on PUCCH formats 2, 3, 4 (TS 38.212 clauses 6.3.1.4, 6.3.1.6)
%   start    : with idle=1, samples the inputs below
%   format   : 2, 3 or 4                  qm: 2 QPSK, 1 pi/2-BPSK (formats 3, 4)
%   n_symb   : symbols of the PUCCH with DM-RS, 1..2 (format 2) or 4..14 (formats 3, 4)
%   dmrs     : bit l = 1: symbol l carries DM-RS, bit 0 is the first symbol. Not used for format 2
%   n_prb    : resource blocks, 1..32     sf: spreading factor, 1, 2 or 4 (1 without spreading)
%   two      : 1: two sequences (CSI of two parts or two priorities). 0: one sequence, a1 and max_rate not used
%   a1       : bits of the first sequence without CRC, 1..65535
%   max_rate : maxCodeRate in hundredths, 1..255 (0.08 is 8). For two priorities the one of priority index 1
%   done     : high for one cycle when all outputs are valid, at most 151 cycles after start. They hold until the next start
%   err      : 1 with done: input out of range or no row of Table 6.3.1.6-1 fits. The lengths are 0, no rows follow
%   e_tot    : E_tot, bits of the PUCCH
%   e1, e2   : E_UCI of the first and the second sequence. One sequence: e1 = e_tot, e2 = 0.
%              e2 = 0 with two = 1: the first sequence fills the PUCCH, the second has no room
%   Rows, only for formats 3 and 4 with two = 1: one per symbol that carries UCI, in time order
%   m..csi2_m: ports of ulsch_mux_hdl / ulsch_demux_hdl, first sequence on csi1, second on csi2, nlqm = qm,
%              ulsch_en = 0. Valid while out_valid = 1, out_last marks the last row
%   next     : takes the row, the next one is there in the next cycle. idle is low until the last row is taken
%   Models: src/uciPucchLengths38212.m, src/pucchMuxConfig38212.m
%#codegen
IDLE = uint8(0); CHECK = uint8(1); FIND = uint8(2); COUNT = uint8(3); TOTAL = uint8(4); LEN = uint8(5); SET = uint8(6);
FIN = uint8(7); ROWS = uint8(8);
persistent st w fr qr sr dr pr sfr tr ar rr bad sum1 num den nRe key sets cs nc nsym mx my mp tot e1re left si nb mm
persistent dn ef eo e1o e2o ov ol n1 n2
if isempty(st)
    st = IDLE; w = uint8(0); fr = uint8(2); qr = uint8(2); sr = uint8(1); dr = fi(0,0,14,0,hdlfimath); pr = uint8(1);
    sfr = uint8(1); tr = false; ar = uint16(0); rr = uint8(1); bad = false; sum1 = uint32(0); num = uint32(0);
    den = uint16(1); nRe = uint16(0); key = uint32(0); sets = uint32(0); cs = uint32(0);
    nc = zeros(3,1,'uint8'); nsym = uint8(0); mx = fi(0,0,9,0,hdlfimath); my = fi(0,0,4,0,hdlfimath);
    mp = uint16(0); tot = uint16(0); e1re = uint16(0); left = uint16(0); si = uint8(1);
    nb = zeros(3,1,'uint16'); mm = zeros(3,1,'uint8');
    dn = false; ef = false; eo = uint16(0); e1o = uint16(0); e2o = uint16(0);
    ov = false; ol = false; n1 = uint16(0); n2 = uint16(0);
end
idle = st == IDLE;  done = dn;  err = ef;
e_tot = eo;  e1 = e1o;  e2 = e2o;  out_valid = ov;  out_last = ol;
m = nRe;  csi1_m = n1;  csi2_m = n2;
rvd_d = uint16(1);  rvd_m = uint16(0);  ack_d = uint16(1);  ack_m = uint16(0);  csi1_d = uint16(1);  csi2_d = uint16(1);

% Shared divider: length of the first sequence, then elements per symbol of the set where it ends
goLen = st == LEN && w == 0;  goSet = st == SET && w == 5;      % every go is awaited
if st == LEN, dNum = fi(num,0,23,0,hdlfimath);  dDen = fi(den,0,9,0,hdlfimath);
else,         dNum = fi(left,0,23,0,hdlfimath); dDen = fi(nc(si),0,9,0,hdlfimath);
end
[dv, q, r] = serialDiv(goLen || goSet, dNum, dDen);
prod = uint16(mx*my);

dn = false;  load = false;
switch st
    case IDLE
        if start
            st = CHECK;  w = uint8(0);  fr = format;  qr = qm;  sr = n_symb;  dr(:) = dmrs;  pr = n_prb;  sfr = sf;
            tr = two;  ar = a1;  rr = max_rate;
            ef = false;  nc = zeros(3,1,'uint8');  nsym = uint8(0);  si = uint8(1);
        end
    case CHECK                                       % registers of this state settle one after the other
        num = bitshift(sum1,6) + bitshift(sum1,5) + bitshift(sum1,2);              % 100*(A1+L)
        if ar <= 11,     sum1 = uint32(ar);
        elseif ar <= 19, sum1 = uint32(ar) + 6;
        else,            sum1 = uint32(ar) + 11;
        end
        if qr == 2, den = bitshift(uint16(rr),1); else, den = uint16(rr); end
        re = bitshift(uint16(pr),3);                                               % 8 or 12 elements per block
        if fr ~= 2, re = re + bitshift(uint16(pr),2); end
        if sfr == 4, nRe = bitshift(re,-2); elseif sfr == 2, nRe = bitshift(re,-1); else, nRe = re; end
        bad = fr < 2 || fr > 4 || qr < 1 || qr > 2 || (fr == 2 && (qr == 1 || sr < 1 || sr > 2)) || ...
              pr < 1 || pr > 32 || (sfr ~= 1 && sfr ~= 2 && sfr ~= 4) || (tr && (ar == 0 || rr == 0));
        w = w + 1;
        if w == 3
            w = uint8(0);
            if bad,         st = FIN;
            elseif fr == 2, st = TOTAL;  nsym = sr;
            else,           st = FIND;
            end
        end
    case FIND                                        % key and sets hold table row w-1
        if w ~= 0 && key == bitshift(uint32(sr),14) + uint32(dr)
            st = COUNT;  cs = sets;  w = uint8(0);
        elseif w == 17
            st = FIN;  bad = true;
        else
            [key, sets] = pucchSetRom(w);  w = w + 1;
        end
    case COUNT                                       % symbols of each set
        if bitand(cs,uint32(3)) == 0
            st = TOTAL;
        else
            s = uint8(bitand(cs,uint32(3)));  nc(s) = nc(s) + 1;  nsym = nsym + 1;  cs = bitshift(cs,-2);
        end
    case TOTAL
        mx(:) = nRe;  my(:) = nsym;  w = w + 1;
        if w == 3
            tot = mp;  e1re = mp;  w = uint8(0);
            if tr, st = LEN; else, st = FIN; end
        end
    case LEN                                         % elements of the first sequence: min(tot, ceil(num/den))
        w = uint8(1);
        if dv
            if q < tot, e1re = uint16(q) + uint16(r ~= 0); end
            w = uint8(0);
            if fr == 2, st = FIN; else, st = SET; end
        end
    case SET                                         % fill the sets one after the other
        if w == 0, left = e1re; end
        mx(:) = nRe;  my(:) = nc(si);
        nextSet = false;
        if w < 4
            w = w + 1;
        elseif w == 4
            if left >= mp                            % the whole set, also if it is empty
                nb(si) = nRe;  mm(si) = uint8(0);  left = left - mp;  nextSet = true;
            else
                w = uint8(5);
            end
        elseif w == 5
            w = uint8(6);
        elseif dv
            nb(si) = uint16(q);  mm(si) = uint8(r);  left = uint16(0);  nextSet = true;
        end
        if nextSet
            w = uint8(1);
            if si == 3, st = FIN;  cs = sets; else, si = si + 1; end
        end
    case FIN
        dn = true;  ef = bad;  st = IDLE;
        eo = uint16(0);  e1o = uint16(0);  e2o = uint16(0);
        if ~bad
            if qr == 2, eo = bitshift(tot,1);  e1o = bitshift(e1re,1);  e2o = bitshift(tot - e1re,1);
            else,       eo = tot;  e1o = e1re;  e2o = tot - e1re;
            end
            if tr && fr ~= 2, st = ROWS;  load = true; end
        end
    otherwise
        load = next;
end
mp = prod;
if load
    s = uint8(bitand(cs,uint32(3)));
    if s == 0
        ov = false;  ol = false;  st = IDLE;
    else
        n1 = nb(s);
        if mm(s) ~= 0, n1 = n1 + 1;  mm(s) = mm(s) - 1; end
        n2 = nRe - n1;  ov = true;
        cs = bitshift(cs,-2);  ol = bitand(cs,uint32(3)) == 0;
    end
end
end
