function [idle, in_ready, out_bit, out_valid, out_last, sfn, hrf, ext, crc_ok] = ...
    pbch_payload_rx_hdl(start, nssb, ncellid, in_bit, in_valid)
%pbch_payload_rx_hdl Receive side of pbch_payload_hdl: CRC24C check, descrambling, deinterleaving
%   start    : with idle=1, samples nssb (see pbch_payload_hdl) and ncellid
%   in_bit   : 56 bits from the polar decoder, taken when in_valid && in_ready, gaps allowed.
%              in_ready stays 1 until the last one
%   out_bit  : 24 bits of BCCH-BCH-Message on consecutive cycles
%   sfn, hrf, ext, crc_ok : hold with out_valid. sfn: all 10 bits; ext: payload bits A+5..A+7, A+5 is the MSB
%#codegen
IDLE = uint8(0); LOAD = uint8(1); SKIP = uint8(2); DESC = uint8(3); OUT = uint8(4);
persistent st rx ns n x1 x2 crc ok bo bv bl
if isempty(st)
    st = IDLE; rx = false(32,1); ns = uint8(0); n = uint16(0);
    x1 = uint32(1); x2 = uint32(0); crc = uint32(0); ok = false;
    bo = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == LOAD;
out_bit = bo;  out_valid = bv;  out_last = bl;  crc_ok = ok;
ab = false(32,1);                                        % payload bits after Table 7.1.1-1, wiring only
for i = coder.unroll(1:32)
    ab(coder.const(double(pbchSource(uint16(i-1))) + 1)) = rx(i);
end
sfn = uint16(0);
for i = 1:6, sfn = bitor(bitshift(sfn,1), uint16(ab(i+1))); end    % 6 MSBs, message bits 1..6
for i = 1:4, sfn = bitor(bitshift(sfn,1), uint16(ab(i+24))); end   % 4 LSBs, payload bits 24..27
hrf = ab(29);
ext = uint8(0);
for i = 1:3, ext = bitor(bitshift(ext,1), uint8(ab(i+29))); end

bo = false;  bv = false;  bl = false;
adv = false;
switch st
    case IDLE
        if start
            st = LOAD;  n = uint16(0);  crc = uint32(0);
            ns = bitand(nssb, uint8(3));
            x1 = uint32(1);  x2 = uint32(ncellid);
        end
    case LOAD
        if in_valid
            if n < 32, rx(n+1) = in_bit; end
            crc = crcStep(crc, in_bit, uint32(11710743));
            n = n + 1;
            if n == 56, st = SKIP;  n = uint16(0);  ok = crc == 0; end
        end
    case SKIP                                        % SFN bits 3 and 2 are not scrambled: positions 6 and 24
        adv = true;
        n = n + 1;
        if n == pbchSkip(rx(7), rx(25), ns), st = DESC;  n = uint16(0); end
    case DESC
        adv = ~(n == 6 || n == 24 || n == 0 || ...   % SFN bits 3 and 2, half frame bit, SSB index bits
            (n == 2 && ns >= 1) || (n == 3 && ns >= 2) || (n == 5 && ns >= 3));
        rx(n+1) = xor(rx(n+1), adv && bitget(bitxor(x1,x2),1) == 1);
        n = n + 1;
        if n == 32, st = OUT;  n = uint16(0); end
    otherwise
        bo = ab(n+1);  bv = true;
        n = n + 1;
        if n == 24, st = IDLE;  bl = true; end
end
if adv, [x1, x2] = goldStep(x1, x2); end
end
