function f = csiFieldsBeam38212(cfg)
%csiFieldsBeam38212 Fields of one beam, interference or prediction report, TS 38.212 Tables 6.3.1.1.2-8 to -8H
%   f: n-by-2 cell {name, width} in the order of the table. All these reports have one part.
%   cfg.reportQuantity, optional fields after the colon:
%   'cri-RSRP' 'ssb-Index-RSRP' 'cri-SINR' 'ssb-Index-SINR', and each with '-Index' added (Tables -8, -8A, -8G):
%        nrofReportedRS, default 1. With Release 15 group based reporting set it to 2.
%   'cri-RSRP' 'ssb-Index-RSRP' with one of:
%        nrofReportedGroups                         groups from two resource sets (Table -8B)
%        nrOfReportedCells, nrofReportedRSPerCell   L1/L2-triggered mobility (Table -8C)
%        nrofReportedPredictedRS, nrofTimeInstance  predicted beams (Tables -8E, -8F)
%   'cli-RSSI' : nrofReportedRS (Table -8D)        'rs-PAI' (Table -8H)
%   Resource counts nCsiRs, nSsb, nCliRssi, nrofTransmissionOccasion: see csiFieldWidths38212.
%   For Tables -8B and -8C and predictions they count the set that the index points into.
w = csiFieldWidths38212(struct('nCsiRs',get('nCsiRs',1), 'nSsb',get('nSsb',1), 'nCliRssi',get('nCliRssi',1), ...
    'nrofTimeInstance',get('nrofTimeInstance',1), 'nrofTransmissionOccasion',get('nrofTransmissionOccasion',0)), 1);
q = cfg.reportQuantity;
if strcmp(q, 'rs-PAI'), f = {'RSPAI', w.RSPAI};  return, end
if strcmp(q, 'cli-RSSI')
    f = list(get('nrofReportedRS',1), 'MRI', 'CLIRSSI', '');  return
end
t = regexp(q, '^(cri|ssb-Index)-(RSRP|SINR)(-Index)?$', 'tokens', 'once');
assert(~isempty(t), 'csi:quantity', '%s is not a beam report', q);
if strcmp(t{1}, 'cri'), id = 'CRI'; else, id = 'SSBRI'; end
special = isfield(cfg, {'nrofReportedGroups','nrOfReportedCells','nrofReportedPredictedRS'});
assert(sum(special) == 0 || (sum(special) == 1 && strcmp(t{2},'RSRP') && isempty(t{3})), 'csi:quantity', ...
    'this kind of report exists only for RSRP without CapabilityIndex, one kind at a time');
if special(1)                                          % groups g, members #1 and #2 of each
    s = compose('_g%d', repelem(1:cfg.nrofReportedGroups, 2));
    f = [{'ResourceSetIndicator', 1}; list(numel(s), id, t{2}, s, repmat(1:2, 1, cfg.nrofReportedGroups))];
elseif special(2)
    f = list(cfg.nrOfReportedCells*cfg.nrofReportedRSPerCell, id, t{2}, '');
elseif special(3)                                      % K beams for each of N time instances
    K = cfg.nrofReportedPredictedRS;  N = get('nrofTimeInstance',1);
    f = cell(0,2);  s = '';
    if N > 1, f = {'TimeInstance', w.TimeInstance};  s = compose('_t%d', repelem(1:N, K)); end
    f = [f; list(K*N, id, t{2}, s, repmat(1:K, 1, N))];
else
    f = list(get('nrofReportedRS',1), id, t{2}, '');
    if ~isempty(t{3}), n = get('nrofReportedRS',1);  f = [f; [compose('CapabilityIndex%d',1:n); num2cell(2*ones(1,n))].']; end
end

    function v = get(name, default)
        v = default;
        if isfield(cfg, name), v = cfg.(name); end
    end
    function f = list(n, id, quantity, s, k)
        % n resource indexes, one absolute value, n-1 differential values
        if nargin < 5, k = 1:n; end
        if isempty(s), s = repmat({''}, 1, n); end
        f = cell(2*n, 2);
        for m = 1:n
            f(m,:) = {sprintf('%s%d%s', id, k(m), s{m}), w.(id)};
            if m == 1, d = ''; else, d = 'd'; end
            f(n+m,:) = {sprintf('%s%s%d%s', d, quantity, k(m), s{m}), w.([d quantity])};
        end
    end
end
