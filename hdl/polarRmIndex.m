function [a, last, ready] = polarRmIndex(load, step, lg, n, e, off, ibil)
%polarRmIndex Address generator of polar rate matching: transmitted bit f_k is coded bit d_a
%   load : restart at k = 0, step: go to k+1, last: k = E-1
%   ready: a is valid. With ibil=1 the triangle size T is searched first, one candidate per cycle.
%   TS 38.212 clauses 5.4.1.1 to 5.4.1.3
%#codegen
persistent t s found col inc idx k
if isempty(t)
    t = uint16(1); s = uint16(1); found = false; col = uint16(0); inc = uint16(1);
    idx = uint16(0); k = uint16(0);
end
a = polarSubblock(bitand(idx + off, n - 1), lg);
last = k == e - 1;
ready = found;
if load
    t = uint16(1);  s = uint16(1);  found = ~ibil;
    col = uint16(0);  idx = uint16(0);  k = uint16(0);  inc = uint16(1);
elseif ~found                                      % smallest T with s = T(T+1)/2 >= E
    if s >= e
        found = true;  inc = t;
    else
        t = t + 1;  s = s + t;
    end
elseif step
    k = k + 1;
    if ~ibil
        idx = idx + 1;
    else                                           % row i holds T-i bits, so one row down is T-i further
        nx = idx + inc;
        if inc > col + 1 && nx < e
            idx = nx;  inc = inc - 1;
        else
            col = col + 1;  idx = col;  inc = t;
        end
    end
end
end
