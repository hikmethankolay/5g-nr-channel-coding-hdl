function [idle, in_ready, out_soft, out_valid, out_last] = uci_concat_hdl(start, rx, a, e, in_soft, in_valid)
%uci_concat_hdl TS 38.212 clause 5.5 for UCI: the padding bit after two code blocks when E_UCI is odd
%   start    : with idle=1, samples rx, a (A, 12..1706) and e (E_UCI)
%   rx = 0   : transmitter. Passes the bits of both rate matched blocks (0 or 1) and adds the 0 at the end
%   rx = 1   : receiver. Passes the soft values of both blocks and removes the one of the padding bit
%   With one code block or an even E every value passes unchanged.
%   out_last : last output value of the UCI sequence
%#codegen
persistent run add drop n o v l
if isempty(run)
    run = false; add = false; drop = false; n = uint32(0); o = fi(0,1,6,0,hdlfimath); v = false; l = false;
end
flush = add && n == 1;                                 % the added 0 needs no input
idle = ~run;  in_ready = run && ~flush;
out_soft = o;  out_valid = v;  out_last = l;

take = run && (in_valid || flush);
v = take && ~(drop && n == 1);
if drop, l = take && n == 2; else, l = take && n == 1; end
if flush, o(:) = 0; else, o(:) = in_soft; end
if ~run
    if start
        run = true;  n = e;
        odd = (a >= 1013 || (a >= 360 && e >= 1088)) && bitget(e,1) == 1;
        add = odd && ~rx;  drop = odd && rx;
    end
elseif take
    if n == 1, run = false; end
    n = n - 1;
end
end
