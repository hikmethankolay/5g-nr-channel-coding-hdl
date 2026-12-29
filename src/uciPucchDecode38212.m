function [v, ok] = uciPucchDecode38212(llr, p, nAck, nSr, cfgs)
%uciPucchDecode38212 Receiver of UCI on PUCCH: soft values to field values, TS 38.212 clause 6.3.1 in reverse
%   llr : integers -31 to 31 in transmission order, positive = bit 0, after descrambling
%   p   : as for uciPucchLengths38212 and pucchMultiplex38212. nPrb is the number of resource blocks really used.
%         With maxCodeRate, CSI that does not fit is taken as dropped, see pucchSelectCsi38213
%   nAck, nSr: number of HARQ-ACK and SR bits.  cfgs: the CSI report configurations in priority order, each a
%         cfg of csiFieldsReport38212 (cri-RI-...) or csiFieldsBeam38212
%   v   : struct with ack, sr and the value of every CSI field, named as in uciPucchFields38212
%   ok  : CRC result of each code block (see uciDecode38212)
%   Fields that could not be decoded are missing in v: all CSI fields if a CRC of the first sequence fails, those
%   of part 2 if its CRC fails. For the warning csi:ambiguous see layouts below.
%   The size of CSI part 2 follows from the ranks in part 1, so the two sequences are decoded one after the other.
fields = @(v) fieldLists(cfgs, v, p, nAck, nSr);
[f1, f2] = fields(struct);  two = iscell(f2);
A = nAck + nSr + sum([f1{:,2}]);
if size(f1,1) > 0, A = max(A, 3); end                   % zeros behind a short RS-PAI report
E = uciPucchLengths38212([A ones(1,two)], p);
if two, [g1, g2] = pucchDemultiplex38212(llr, E(1), p); else, g1 = llr; end
[a, ok] = uciDecode38212(g1, A, p.Qm);
v = struct('ack', a(1:nAck), 'sr', a(nAck+(1:nSr)));
if ~all(ok), return, end
csi = a(nAck+nSr+1:end);
for n = 1:3                                            % CRI, then RI, then the fields whose width follows from them
    head = unpackFields38212(f1, csi);
    f1 = fields(head);
end
if two
    v = join(v, unpackFields38212(f1, csi));
    [i13, list] = layouts(fields, head, 2);  ok2 = false;
    for k = numel(list):-1:1
        [a, c] = uciDecode38212(g2, max(3, sum([list{k}{:,2}])), p.Qm);     % at least 3 bits, clause 6.3.1.1.2
        [u{k}, fits(k)] = unpack(list{k}, i13(:,[1 1+k]), a);
        fits(k) = fits(k) && all(c);
        if k == numel(list) || fits(k), ok2 = c; end
    end
    if ~any(fits), ok2(:) = false; end
    ok = [ok, ok2];
else
    [i13, list] = layouts(fields, head, 1);
    for k = numel(list):-1:1, [u{k}, fits(k)] = unpack(list{k}, i13(:,[1 1+k]), csi); end
end
if sum(fits) == 1
    v = join(v, u{fits});
elseif sum(fits) > 1
    warning('csi:ambiguous', 'the CSI bits fit both values of i_1,3; the CSI fields are left out');
end
end
function [u, fits] = unpack(f, i13, bits)
% fits: i_1,3 has the value that this layout assumes (or was dropped), and all padding is zero
u = unpackFields38212(f, bits);
fits = ~any(bits(sum([f{:,2}])+1:end));
for k = 1:size(i13,1), fits = fits && (~isfield(u, i13{k,1}) || u.(i13{k,1}) == i13{k,2}); end
for n = f(startsWith(extractAfter(f(:,1), '_'), 'pad'), 1).', fits = fits && u.(n{1}) == 0; end
end
function a = join(a, b)
for n = fieldnames(b).', a.(n{1}) = b.(n{1}); end
end
function [f1, f2] = fieldLists(cfgs, v, p, nAck, nSr)
% Field lists for the values known so far, without what the terminal had to drop
r = cell(size(cfgs));  names = fieldnames(v);
for n = 1:numel(cfgs)
    if startsWith(cfgs{n}.reportQuantity, 'cri-RI')
        x = sprintf('n%d_', n);  own = struct;
        for s = names(startsWith(names, x)).', own.(s{1}(numel(x)+1:end)) = v.(s{1}); end
        r{n} = csiFieldsReport38212(cfgs{n}, csiReportedValues38212(cfgs{n}, own));
    else
        r{n} = csiFieldsBeam38212(cfgs{n});
    end
end
if isfield(p, 'maxCodeRate') && ~isempty(r), [~, r] = pucchSelectCsi38213(p, nAck, nSr, r); end
[f1, f2] = uciPucchFields38212(r);
end
function [i13, list] = layouts(fields, v, part)
% typeI-SinglePanel-r19 ModeA above rank 4: the widths behind i_1,3 depend on its value. With N2 = 1 even the size of
% part 2 or, in a one-part report, of the padding in front of the PMI depends on it. The receiver has to try both.
% i13: field name and its value in each layout.  list: the field list of each layout.
f = pick(v);
names = f(~cellfun(@isempty, regexp(f(:,1), '^n\d+_i13(_s\d+)?$')), 1);
i13 = cell(0,2);  list = {f};
for k = 1:numel(names)
    w = v;  w.(names{k}) = 0;  g = pick(w);  w.(names{k}) = 1;
    if ~isequal(g, pick(w)), i13(end+1,1:2) = {names{k}, 0}; end %#ok<AGROW>
end
n = size(i13,1);
for k = 0:2^n-1
    w = v;
    for j = 1:n, i13{j,2+k} = bitget(k, j);  w.(i13{j,1}) = bitget(k, j); end
    list{k+1} = pick(w);
end
    function f = pick(w)
        [f, f2] = fields(w);
        if part == 2, f = f2; end
    end
end
