function s = ulschPlace38212(p, G)
%ulschPlace38212 Which stream owns each PUSCH resource element, TS 38.212 V20.0.0 clause 6.2.7 steps 1 to 5
%   p, G: see ulschMuxConfig38212.  All counts below are resource elements (RE), not coded bits.
%   s.own{l}  : owner of each RE of symbol l: 1 UL-SCH, 2 HARQ-ACK/CG-UCI, 3 CSI part 1, 4 CSI part 2, 0 none
%   s.ord{l}  : which group of nlqm coded bits (1, 2, ...) of the owner goes there
%   s.punct{l}: same number for a HARQ-ACK group that overwrites the owner (step 5), otherwise 0
%   s.T       : one row per symbol, see ulschMuxConfig38212
%   s.multi   : symbols in which one stream was placed twice, because the first hop ran over into them
%   s.nRvd    : number of reserved REs in each symbol
N = numel(p.mUlsch);  dmrs = p.dmrs(:).' ~= 0;
cg = isfield(p,'cg') && p.cg;                           % CG-UCI, UTO-UCI or UEIRI present, alone or with HARQ-ACK
assert(~cg || p.ulsch || ~p.nHop1, 'ulschMux:cg', 'clause 6.2.7 has no hop split for CG-UCI without UL-SCH');
few = p.oAck <= 2 && ~cg;
first = 1;  last = N;
if p.nHop1, first = [1 p.nHop1+1];  last = [p.nHop1 N]; end
nHop = numel(first);  l1 = first;  lCsi = first;
for i = 1:nHop
    k = first(i) - 1 + find(dmrs(first(i):last(i)), 1);
    assert(~isempty(k), 'ulschMux:dmrs', 'every hop needs a DM-RS symbol');
    l1(i) = min([k - 1 + find(~dmrs(k:N), 1), N+1]);    % first symbol after the first DM-RS symbols
    lCsi(i) = min([first(i) - 1 + find(~dmrs(first(i):N), 1), N+1]);
end
own = cell(1,N);  uci = own;  rvd = own;
for l = 1:N
    own{l} = p.ulsch*ones(1, p.mUlsch(l));
    if ~dmrs(l), uci{l} = 1:p.mUlsch(l); end
end
ord = cellfun(@(x) 0*x, own, 'UniformOutput', false);  punct = ord;
T = [p.mUlsch(:), repmat([1 0], N, 4)];  multi = false(1,N);

% Number of elements per hop
g = G/p.nlqm;  gAck = g(1);  g1 = g(2);  g2 = g(3);  gRvd = few*p.gAckRvd/p.nlqm;
if nHop == 2
    half = @(x) [floor(x/2) ceil(x/2)];
    m = cellfun(@numel, uci);
    M1 = sum(m(1:last(1)));  M2 = sum(m(first(2):N));  M3 = sum(m(l1(1):last(1)));
    ack = half(gAck);  c1 = half(g1);  c2 = half(g2);  gRvd = half(gRvd);
    if ~p.ulsch && any(g)
        assert(g1 > 0 && (gAck > 0 || g2 > 0), 'ulschMux:split', ['clause 6.2.7 has no split for this case: ' ...
            'without UL-SCH, CSI part 1 comes with CSI part 2 or with (padded, clause 6.3.2.1.1) HARQ-ACK']);
        if gAck > 0, ack(1) = min(ack(1), M3);  ack(2) = gAck - ack(1); end
        if g2 == 0
            c1(1) = M1 - ack(1);
        elseif gAck > 0 && ~few
            c1(1) = min(c1(1), M1 - ack(1));
        else
            c1(1) = min(c1(1), M1 - gRvd(1));
        end
        c1(2) = g1 - c1(1);
        if g2 > 0, c2 = [M1 M2] - ~few*ack - c1; end
    end
else
    ack = gAck;  c1 = g1;  c2 = g2;
end

rvdFits = place(1, gRvd, l1);                           % step 1
assert(rvdFits || (gAck == 0 && g1 == 0), 'ulschMux:overflow', 'reserved HARQ-ACK elements do not fit');
if ~few, need(place(2, ack, l1)); end                   % steps 2 and 2A
need(place(3, c1, lCsi));                               % step 3
need(place(4, c2, lCsi));
n = 0;
for l = 1:N                                             % step 4
    u = own{l} == 1;
    ord{l}(u) = n + (1:nnz(u));  n = n + nnz(u);
end
if few, need(place(5, ack, l1)); end                    % step 5
s = struct('T',T, 'multi',multi, 'nRvd',cellfun(@numel, rvd));
s.own = own;  s.ord = ord;  s.punct = punct;

    function need(ok)
        assert(ok, 'ulschMux:overflow', 'the coded UCI does not fit into the PUSCH');
    end
    function ok = place(step, want, from)
        % The loops of the clause do not stop at the end of a hop, only the PUSCH ends them
        ok = true;  cnt = 0;  col = [2 4 6 8 4];  col = col(step);
        for h = 1:nHop
            q = from(h);  r = want(h);
            while r > 0
                if q > N, ok = false;  return, end
                switch step
                    case 3,    set = setdiff(uci{q}, rvd{q});
                    case 5,    set = rvd{q};
                    otherwise, set = uci{q};
                end
                a = numel(set);
                if a > 0
                    if r >= a, d = 1;  c = a; else, d = floor(a/r);  c = r; end
                    x = set((0:c-1)*d + 1);
                    if step == 1
                        rvd{q} = union(rvd{q}, x);
                    elseif step == 5
                        punct{q}(x) = cnt + (1:c);      % a second hop may overwrite the first one
                    else
                        own{q}(x) = step;  ord{q}(x) = cnt + (1:c);  uci{q} = setdiff(uci{q}, x);
                    end
                    multi(q) = multi(q) || T(q,col+1) > 0;
                    T(q,col:col+1) = [d c];
                    r = r - c;  cnt = cnt + c;
                end
                q = q + 1;
            end
        end
    end
end
