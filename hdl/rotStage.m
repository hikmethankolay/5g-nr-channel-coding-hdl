function [rOut, lOut] = rotStage(rIn, lIn, rAmt, lAmt, s)
%rotStage Three binary stages (weights 2^s..2^(s+2)) of the variable-size rotator.
%   After all nine stages: y(r) = rIn>>P for r < Zc-P, lIn<<(Zc-P) above, i.e. x(mod(r+P,Zc)).
%#codegen
coder.inline('always');
rOut = rIn;  lOut = lIn;
for k = coder.unroll(s:s+2)
    d = coder.const(2^k);
    if bitget(rAmt, k+1) == 1
        rOut = [rOut(d+1:end); zeros(d,1,'like',rIn)];
    end
    if bitget(lAmt, k+1) == 1
        lOut = [zeros(d,1,'like',lIn); lOut(1:end-d)];
    end
end
end
