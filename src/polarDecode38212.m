function [c, ok] = polarDecode38212(llr, K, E, crcSel, rnti)
%polarDecode38212 CRC-aided SC list decoder (list size 4), bit-exact model of polar_decoder_hdl
%   Decodes the code of TS 38.212 clause 5.3.1. The spec defines the encoder only; this algorithm is ours.
%   llr   : N-by-1 integers in [-32,31] in d_0..d_{N-1} order, after rate recovery, positive = bit 0
%   K, E  : bits to decode including CRC, rate matching output length
%   crcSel: 0 CRC6, 1 CRC11 (uplink), 2 CRC24C (BCH), 3 CRC24C with 24 ones in front (DCI, clause 7.3.2)
%   rnti  : used by crcSel 3 only, unmasks the last 16 CRC bits (default 0)
%   c     : K-by-1 bits c_0..c_{K-1} as sent (CRC still masked), ok: the CRC holds
%   Word lengths: input 6 bit, internal LLR 8 bit (+-127), path metric 10 bit, all saturating.
if nargin < 5, rnti = 0; end
[n, kind, pos] = polarDecodeConfig38212(K, E, 10 - (crcSel >= 2));
N = 2^n;
assert(numel(llr) == N && all(llr >= -32 & llr <= 31 & llr == round(llr)), 'polar:llr', ...
    'need N = %d integer LLRs in [-32,31]', N);
Lmax = 127;  PMmax = 1023;
A = cell(1,n+1);  A{n+1} = repmat(double(llr(:)), 1, 4);  % A{s+1}: 2^s LLRs of the current stage s node
B = cell(1,n);                                  % B{s+1}: bits of the last finished left node of size 2^s
pm = [0 Inf Inf Inf];                           % path metric, Inf: path not in use yet
y = zeros(5,4);                                 % parity check registers y_0..y_4 per path
u = zeros(N,4);
for i = 0:N-1
    % LLRs from the first stage that changed down to the leaf
    if i == 0, s = n; else, s = find(bitget(i, 1:n), 1); end
    for t = s:-1:1
        h = 2^(t-1);  a = A{t+1}(1:h,:);  b = A{t+1}(h+1:end,:);
        if t == s && i > 0
            A{t} = max(min(b + (1-2*B{t}).*a, Lmax), -Lmax);                 % g
        else
            A{t} = (1 - 2*xor(a<0, b<0)) .* min(min(abs(a), abs(b)), Lmax);  % f
        end
    end
    % Leaf decision
    lam = A{1};  hard = double(lam < 0);
    y = y([2:5 1],:);
    if kind(i+1) == 1
        cand = [pm + hard.*abs(lam), pm + (1-hard).*abs(lam)];               % u = 0, then u = 1
        cand(cand < Inf) = min(cand(cand < Inf), PMmax);
        [pm, ix] = sort(cand);                                               % stable
        pm = pm(1:4);  ix = ix(1:4) - 1;
        par = mod(ix,4) + 1;  v = floor(ix/4);
        u = u(:,par);  y = y(:,par);
        y(1,:) = xor(y(1,:), v);
        A = cellfun(@(x) x(:,par), A, 'UniformOutput', false);
        for t = 1:n, if ~isempty(B{t}), B{t} = B{t}(:,par); end, end
    else
        v = (kind(i+1) == 2) * y(1,:);
        pm = pm + (v ~= hard).*abs(lam);
        pm(pm < Inf) = min(pm(pm < Inf), PMmax);
    end
    pm = pm - min(pm);
    u(i+1,:) = v;
    % Bits of every node that this leaf completes
    x = v;  t = 0;
    while bitget(i, t+1)
        x = [xor(B{t+1}, x); x];  t = t + 1; %#ok<AGROW>
        if t == n, break, end
    end
    if t < n, B{t+1} = x; end
end
% Most likely path that passes the CRC, else the most likely path
[~, ix] = sort(pm);
poly = {'6','11','24C','24C'};
for p = ix([1:4 1])
    c = zeros(K,1);  c(pos(kind==1)+1) = u(kind==1, p);
    r = c;
    if crcSel == 3, r(K-15:K) = xor(r(K-15:K), bitget(rnti, 16:-1:1).'); end
    [~, rem] = crc38212(r, poly{crcSel+1}, crcSel == 3);
    ok = ~any(rem);
    if ok, break, end
end
end
