function g = ulschLiteral(p, gUlsch, gAck, gCsi1, gCsi2)
%ulschLiteral Second, independent version of TS 38.212 clause 6.2.7: the loops of the clause written out
%   Counts coded bits and keeps the sets phiUL, phiUCI, phiRvd as in the text. Same inputs as
%   ulschMultiplex38212. Used by the tests where 5G Toolbox has no function.
%   Step 2A prints m_count(1) in its two comparisons; m_count(i) is used here, as in every other step.
N = numel(p.mUlsch);  NLQ = p.nlqm;  cg = isfield(p,'cg') && p.cg;
G_ACK = numel(gAck);  G_1 = numel(gCsi1);  G_2 = numel(gCsi2);
phiUL = cell(1,N);  phiUCI = cell(1,N);  phiRvd = cell(1,N);
for l = 0:N-1
    phiUL{l+1} = 0:p.mUlsch(l+1)-1;
    if ~p.dmrs(l+1), phiUCI{l+1} = phiUL{l+1}; end
end
Muci = cellfun(@numel, phiUCI);
Nhop = 1 + (p.nHop1 > 0);  start = [0 p.nHop1];
l_ = zeros(1,Nhop);  lcsi = zeros(1,Nhop);
for i = 1:Nhop
    l = start(i);  while l < N && p.dmrs(l+1), l = l+1; end
    lcsi(i) = l;
    l = start(i);  while l < N && ~p.dmrs(l+1), l = l+1; end
    while l < N && p.dmrs(l+1), l = l+1; end
    l_(i) = l;
end
lo = @(G) NLQ*floor(G/(2*NLQ));  hi = @(G) NLQ*ceil(G/(2*NLQ));
Grvd = p.gAckRvd;
if Nhop == 1
    GA = G_ACK;  G1 = G_1;  G2 = G_2;  GR = Grvd;
else
    M1 = sum(Muci(1:p.nHop1));  M2 = sum(Muci(p.nHop1+1:N));  M3 = sum(Muci(l_(1)+1:p.nHop1));
    GR = [lo(Grvd) hi(Grvd)];
    GA = [lo(G_ACK) hi(G_ACK)];  G1 = [lo(G_1) hi(G_1)];  G2 = [lo(G_2) hi(G_2)];
    if ~p.ulsch
        if G_ACK > 0 && G_1 > 0 && G_2 == 0
            GA(1) = min(lo(G_ACK), M3*NLQ);  GA(2) = G_ACK - GA(1);
            G1(1) = M1*NLQ - GA(1);          G1(2) = G_1 - G1(1);
        elseif G_ACK > 0 && G_1 > 0 && G_2 > 0
            GA(1) = min(lo(G_ACK), M3*NLQ);  GA(2) = G_ACK - GA(1);
            if p.oAck > 2
                G1(1) = min(lo(G_1), M1*NLQ - GA(1));  G1(2) = G_1 - G1(1);
                G2 = [M1*NLQ - GA(1) - G1(1), M2*NLQ - GA(2) - G1(2)];
            else
                G1(1) = min(lo(G_1), M1*NLQ - GR(1));  G1(2) = G_1 - G1(1);
                G2 = [M1*NLQ - G1(1), M2*NLQ - G1(2)];
            end
        elseif G_1 > 0 && G_2 > 0
            G1(1) = min(lo(G_1), M1*NLQ - GR(1));  G1(2) = G_1 - G1(1);
            G2 = [M1*NLQ - G1(1), M2*NLQ - G1(2)];
        end
    end
end
gb = zeros(NLQ, max(p.mUlsch), N);                              % g_bar(v,k,l)
if p.oAck <= 2 && ~cg                                           % step 1
    for i = 1:Nhop
        l = l_(i);  m = 0;
        while m < GR(i) && l < N
            M = numel(phiUCI{l+1});
            if M > 0
                if GR(i)-m >= M*NLQ, d = 1;  n = numel(phiUL{l+1});
                else, d = floor(M*NLQ/(GR(i)-m));  n = ceil((GR(i)-m)/NLQ); end
                for j = 0:n-1, phiRvd{l+1} = union(phiRvd{l+1}, phiUL{l+1}(j*d+1));  m = m + NLQ; end
            end
            l = l+1;
        end
    end
end
if cg || p.oAck > 2, walk(gAck, GA, l_, 'uci'); end             % steps 2 and 2A
walk(gCsi1, G1, lcsi, 'temp');                                  % step 3
walk(gCsi2, G2, lcsi, 'uci');
if p.ulsch                                                      % step 4
    m = 0;
    for l = 0:N-1
        for k = phiUL{l+1}
            for v = 0:NLQ-1, gb(v+1,k+1,l+1) = gUlsch(m+1);  m = m+1; end
        end
    end
    assert(m == numel(gUlsch), 'ulschMux:length', 'UL-SCH length');
end
if p.oAck <= 2 && ~cg, walk(gAck, GA, l_, 'rvd'); end           % step 5
g = zeros(0,1);                                                 % step 6, all elements of the symbol
for l = 0:N-1, g = [g; reshape(gb(:,1:p.mUlsch(l+1),l+1), [], 1)]; end %#ok<AGROW>

    function walk(bits, Gi, from, kind)
        all_ = 0;
        for h = 1:Nhop
            ll = from(h);  mi = 0;
            while mi < Gi(h)
                assert(ll < N, 'ulschMux:overflow', 'loop runs past the PUSCH');
                switch kind
                    case 'uci',  S = phiUCI{ll+1};
                    case 'temp', S = setdiff(phiUCI{ll+1}, phiRvd{ll+1});
                    case 'rvd',  S = phiRvd{ll+1};
                end
                A = numel(S);
                if A > 0
                    if Gi(h)-mi >= A*NLQ, dd = 1;  nn = A;
                    else, dd = floor(A*NLQ/(Gi(h)-mi));  nn = ceil((Gi(h)-mi)/NLQ); end
                    tmp = zeros(1,0);
                    for jj = 0:nn-1
                        kk = S(jj*dd+1);  tmp = [tmp kk]; %#ok<AGROW>
                        for vv = 0:NLQ-1
                            gb(vv+1,kk+1,ll+1) = bits(all_+1);  all_ = all_+1;  mi = mi+1;
                        end
                    end
                    if ~strcmp(kind,'rvd')
                        phiUCI{ll+1} = setdiff(phiUCI{ll+1}, tmp);
                        phiUL{ll+1} = setdiff(phiUL{ll+1}, tmp);
                    end
                end
                ll = ll+1;
            end
        end
    end
end
