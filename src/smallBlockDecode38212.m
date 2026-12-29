function [c, peak, energy] = smallBlockDecode38212(llr, K, Qm)
%smallBlockDecode38212 Maximum-likelihood decoder for the small block codes, bit-exact with the HDL
%   llr: E-by-1 integers -31..31 (each column is one block), positive means bit 0, after descrambling.
%        "y" positions must be descrambled with the scrambling bit of the position before them.
%   c:   K-by-1 bits.  On a tie the smallest message wins, with c_0 as least significant bit.
%   peak, energy: 1-by-n, correlation of the chosen codeword and sum of the squared soft bits without "x".
%        Without a signal peak^2/energy stays small, whatever E and the scale of llr are.
E = size(llr,1);
if K <= 2                                               % code bit carried by each position, 0 = "x"
    G = [1 0; 0 1; 1 1];  G = G(1:2*K-1, 1:K);
    if K == 1
        pos = zeros(Qm,1);  pos(1:min(Qm,2)) = 1;       % "y" repeats c_0
    elseif Qm == 1
        pos = 1:3;
    else
        pos = zeros(3*Qm,1);  pos([1 2 Qm+1 Qm+2 2*Qm+1 2*Qm+2]) = [1 2 3 1 2 3];
    end
else
    M = readmatrix(fullfile(fileparts(mfilename('fullpath')), '..', 'data', 'small_block_basis.csv'));
    G = M(:,1:K);  pos = 1:32;
end
% Soft combining of repetitions in 12-bit saturating accumulators
acc = zeros(size(G,1), size(llr,2));
for e = 1:E
    i = pos(mod(e-1, numel(pos)) + 1);
    if i > 0, acc(i,:) = max(min(acc(i,:) + llr(e,:), 2047), -2047); end
end
% Correlation with all 2^K codewords
msg = mod(floor((0:2^K-1) ./ 2.^(0:K-1).'), 2);
[peak, best] = max((1 - 2*mod(G*msg, 2)).' * acc, [], 1);  % max returns the first of equal values
c = msg(:, best);
used = pos(mod(0:E-1, numel(pos)) + 1) > 0;
energy = sum(llr(used,:).^2, 1);
end
