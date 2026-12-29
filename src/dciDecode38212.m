function [v, m, info] = dciDecode38212(format, cfg, bits, state)
%dciDecode38212 Received DCI bits to field values and their meaning, formats 0_1, 0_2, 0_3, 1_1, 1_2 and 1_3
%   format: '0_1' .. '1_3'.  cfg: configuration of dciFormat<format>
%   bits  : information bits a_0, a_1, .. without CRC. More bits than the format needs are size alignment padding.
%   state : struct with what the DCI alone does not tell, every field optional:
%     csRnti             CRC scrambled by CS-RNTI. The DFI flag of format 0_1 then decides between the two layouts
%     multipleEntries    values of the time domain resource assignment that schedule several PUSCH or PDSCH (0_1, 1_1)
%     bwpCfg             cell array: element k+1 = configuration if the bandwidth part indicator has the value k,
%                        [] for the active one. See dciBwpSwitch38212
%     nScell             configured SCells, on the primary cell. Turns on the test for the dormancy bitmap (1_1, 1_3)
%     nHoppingOffsets    entries of frequencyHoppingOffsetLists, 2 or 4
%     mappingType        'A' or 'B', if cfg.dmrs has two elements (A first)
%     srsPorts           antenna ports of the SRS resource(s) that the DCI indicates, for one or two resource sets, if
%                        they have fewer ports than the largest of the set
%     codebook1          'ng1n4n1' or 'ng1n2n2', for 8 ports with codebook1 and maxRank 7 or 8
%     pi2BPSK            dmrs-UplinkTransformPrecoding and tp-pi2BPSK configured and pi/2 BPSK used
%     twoTciStates       the downlink antenna port tables with suffix A apply
%   v     : struct with the value of every field, after the changes for another bandwidth part
%   m     : struct with the meaning, for fields whose tables are in TS 38.212 or that TS 38.214 defines in a few lines.
%           In formats 0_3 and 1_3 a cell has its own entry name_<cell>, also for a field shared by all cells.
%           A field of width 0 has a meaning only if the text gives it one (redundancy version 0, antenna ports of value
%           0, one layer).  srsResourceIndicator: .layers, .sri
%           precodingInformationAndNumberOfLayers: .layers, .tpmi
%           antennaPorts: .cdmGroups, .ports, .frontLoad, .nscid.  frequencyDomainResourceAssignment: dciFrequency38212
%           downlinkAssignmentIndex: .counter, .total, .totalOtherGroup.  The text 'reserved' marks a reserved value.
%   info  : .fields the field list, .cfg the configuration with defaults, .cells the scheduled cells (0_3, 1_3),
%           .dormancy bitmap or []. With a bitmap format 1_1 schedules nothing, and 1_3 not
%           the cells without an allocation. m leaves out what is then not scheduled.
if nargin < 4, state = struct; end
s = dciConfig38212(state, struct('csRnti',false, 'multipleEntries',-1, 'bwpCfg',{{[]}}, 'nScell',0, 'nHoppingOffsets',2, ...
    'mappingType','A', 'srsPorts',0, 'codebook1','ng1n4n1', 'pi2BPSK',false, 'twoTciStates',false));
up = format(1) == '0';  many = format(3) == '3';
assert(ismember(format, {'0_1','0_2','0_3','1_1','1_2','1_3'}), 'dci:format', 'unknown format %s', format);
build = str2func(['dciFormat' format]);

% The first fields do not depend on the choices below, so one look at them tells the layout
[fields, c] = build(cfg);
bits = double(bits(:));
v = unpackFields38212(fields, bits);
assert(v.identifierForDciFormats == ~up, 'dci:format', 'the identifier bit does not belong to format %s', format);
layout = {};
if strcmp(format,'0_1') && s.csRnti && v.dfiFlag, layout = {'indicateCG_DFI', true}; end
if isempty(layout) && ismember(format, {'0_1','1_1'}) && ismember(v.timeDomainResourceAssignment, s.multipleEntries)
    names = {'multiplePDSCH','multiplePUSCH'};  layout = {names{1+up}, true};
end
if many && iscell(c.scheduledCellComboList)
    entry = v.scheduledCellsIndicator + 1;
    assert(entry <= numel(c.scheduledCellComboList), 'dci:value', 'no entry %d in scheduledCellComboList', entry);
    layout = {'scheduledCells', entry};
end
if ~isempty(layout)
    cfg.(layout{1}) = layout{2};
    [fields, c] = build(cfg);  v = unpackFields38212(fields, bits);
end

% Special frequency assignment values, on the bits as received
info.dormancy = [];
info.cells = [];
if many
    info.cells = find(arrayfun(@(k) isfield(v, sprintf('modulationAndCodingScheme_%d', k)), 1:numel(c.cells)));
    none = arrayfun(@(k) dciNoAllocation38212(v.(sprintf('frequencyDomainResourceAssignment_%d', k)), ...
        fields{strcmp(fields(:,1), sprintf('frequencyDomainResourceAssignment_%d', k)), 2}, c.cells(k)), info.cells);
    unused = info.cells(none);
    if ~iscell(c.scheduledCellComboList), info.cells = info.cells(~none); end
end
if s.nScell > 0 && ismember(format, {'1_1','1_3'}), info.dormancy = dciDormancy38212(format, fields, v, c, s.nScell); end
if many && ~isempty(info.dormancy), info.cells = setdiff(info.cells, unused); end

other = [];
if isfield(v,'bandwidthPartIndicator') && v.bandwidthPartIndicator < numel(s.bwpCfg), other = s.bwpCfg{v.bandwidthPartIndicator + 1}; end
if ~isempty(other) && (many || isempty(info.dormancy))
    if ~isempty(layout), other.(layout{1}) = layout{2}; end
    [v, fields, c] = dciBwpSwitch38212(format, v, cfg, other);
end
info.fields = fields;  info.cfg = c;
width = containers.Map(fields(:,1), fields(:,2));
m = struct;
if isfield(v, 'harqAckBitmap')                         % CG-DFI: one bit per HARQ process, process 0 first, 1 = ACK
    w = width('harqAckBitmap');  m.harqAckBitmap = bitget(v.harqAckBitmap, w:-1:1);
    return
end

% Fields with a table of their own
put('ulSulIndicator', '1.1.1-1');
put('frequencyHoppingFlag', '1.1.1-3');
put('scheduledCellSetIndicator', '1.1.4-1');
put('scheduledCellsIndicator', pick('1.1.4-2','1.2.4-1'));
if many
    put('timeDomainResourceAssignment', pick('1.1.4-3','1.2.4-2'));
    put('srsRequest', pick('1.1.4-4','1.2.4-6'));
    put('srsOffsetIndicator', pick('1.1.4-5','1.2.4-7'));
    put('rateMatchingIndicator', '1.2.4-3');
    put('zpCsiRsTrigger', '1.2.4-4');
    put('transmissionConfigurationIndication', '1.2.4-5');
    a = c;  if up, a = c.cells(max([1 find([c.cells.sharedSpectrumFR1], 1)])); end
    n = max([c.cells.nBWP_RRC]);
else
    a = c;  n = c.nBWP_RRC;
    if present('srsRequest')
        x = v.srsRequest;  w = width('srsRequest') - c.supplementaryUplink;
        if w == 1, t = '1.1.3-1'; else, t = '1.1.2-24'; end
        m.srsRequest = dciMeaning38212(t, mod(x, 2^w));
        if c.supplementaryUplink, m.srsRequest = [dciMeaning38212('1.1.1-1', floor(x/2^w)) ': ' m.srsRequest]; end
    end
    put('srsOffsetIndicator', '1.1.2-37', c.availableSlotOffsetList - 1);
end
if present('bandwidthPartIndicator')
    if n > 3, m.bandwidthPartIndicator = dciMeaning38212('1.1.2-1', v.bandwidthPartIndicator);
    else, m.bandwidthPartIndicator = sprintf('BWP-Id = %d', v.bandwidthPartIndicator);
    end
end
put('minimumApplicableSchedulingOffsetIndicator', '1.1.2-33');
put('vrbToPrbMapping', '1.2.2-5');
put('tciSelection', '1.2.2-11');
put('coScheduledUeInformation', '1.2.2-12');
access = pick('channelAccessCPextCAPC', 'channelAccessCPext');
if present(access)
    if a.sharedSpectrumFR1 && strcmp(a.channelAccessMode, 'semiStatic')
        put(access, '1.1.1-4A');
    else                                               % the value selects an entry of ul-AccessConfigList
        m.(access) = sprintf('entry %d of ul-AccessConfigList', v.(access) + 1);
    end
end
if present('downlinkAssignmentIndex'), m.downlinkAssignmentIndex = dai; end
if present('cbgTransmissionInformation')               % one row per transport block, group 0 first
    N = c.maxCodeBlockGroupsPerTransportBlock;
    if ~up && c.priorityIndicator && numel(N) > 1, N = N(1 + v.priorityIndicator); end
    if up, nTB = 1 + (max(c.maxRank, c.maxMIMO_Layers) > 4); else, nTB = c.maxNrofCodeWordsScheduledByDCI; end
    m.cbgTransmissionInformation = reshape(bitget(v.cbgTransmissionInformation, N(1)*nTB:-1:1), [], nTB).';
end

% Fields that belong to one cell
if many
    for k = info.cells
        oneCell(c.cells(k), sprintf('_%d', k));
    end
elseif isempty(info.dormancy)
    oneCell(c, '');
end

    function t = pick(u, d), if up, t = u; else, t = d; end, end
    function t = present(name), t = isKey(width, name) && width(name) > 0; end
    function put(name, table, varargin)
        if ~present(name) || (~isempty(varargin) && varargin{1} < 1), return, end
        m.(name) = dciMeaning38212(table, v.(name), varargin{:});
    end
    function x = get(name, suffix)                     % block of the cell, or the field for all cells
        x = 0;
        if isfield(v, [name suffix]), x = v.([name suffix]); elseif isfield(v, name), x = v.(name); end
    end
    function d = dai
        d = struct('counter',v.downlinkAssignmentIndex, 'total',[], 'totalOtherGroup',[]);  x = d.counter;
        code = {''};  nfi = false;
        if isfield(c, 'pdsch_HARQ_ACK_Codebook')
            code = cellstr(c.pdsch_HARQ_ACK_Codebook);
            if c.priorityIndicator && numel(code) > 1, code = code(1 + v.priorityIndicator); end
            if strcmp(code{1}, 'semiStatic'), d.counter = [];  return, end
            if isfield(c, 'nfi_TotalDAI_Included'), nfi = strcmp(code{1},'enhancedDynamic') && c.nfi_TotalDAI_Included; end
            w = 4;
            if strcmp(format,'1_1') && ~nfi && c.nServingCells == 1 && ~(strcmp(code{1},'dynamic') && c.jointFeedback), w = 2; end
            if nfi && c.nServingCells > 1, w = 6; end
        else                                           % format 1_2: configured width
            w = c.downlinkAssignmentIndex(1 + (numel(c.downlinkAssignmentIndex) > 1 && c.priorityIndicator && v.priorityIndicator));
        end
        if w == 6, d.counter = floor(x/16);  d.total = mod(floor(x/4),4);  d.totalOtherGroup = mod(x,4);
        elseif w == 4 && nfi, d.counter = floor(x/4);  d.totalOtherGroup = mod(x,4);
        elseif w == 4, d.counter = floor(x/4);  d.total = mod(x,4);
        end
    end

    function oneCell(b, sfx)
        hop = v.identifierForDciFormats == 0 && get('frequencyHoppingFlag', '') == 1;
        name = ['frequencyDomainResourceAssignment' sfx];
        m.(name) = dciFrequency38212(v.(name), width(name), b, hop, s.nHoppingOffsets);
        nTb = 1 + (isKey(width, ['modulationAndCodingScheme2' sfx]) && width(['modulationAndCodingScheme2' sfx]) > 0);
        on = false(1,2);
        for q = 1:nTb
            t = {'','2'};  t = t{q};
            [rv, ndi] = versions(t, sfx);
            on(q) = ~(nTb == 2 && v.(['modulationAndCodingScheme' t sfx]) == 26 && ...
                (all(rv == 1) || (numel(rv) > 1 && all(rv == 2))));       % TS 38.214 clauses 5.1.3.2 and 6.1.4.2
            m.(['redundancyVersion' t sfx]) = rv;  m.(['newDataIndicator' t sfx]) = ndi;
            if nTb == 2, m.(['transportBlock' char('0'+q) 'Enabled' sfx]) = on(q); end
        end
        if numel(b.dmrs) == 2, b.dmrs = b.dmrs(1 + strcmp(s.mappingType,'B')); end
        b.dmrs = dciConfig38212(b.dmrs, struct('dmrs_Type',1, 'maxLength',1, 'dmrs_TypeEnh',false));
        if up, uplink(b, sfx); else, m.(['antennaPorts' sfx]) = ports(downlinkTable(b.dmrs, present('antennaPorts') || many), max(nnz(on),1), get('antennaPorts', sfx)); end
    end
    function [rv, ndi] = versions(t, sfx)              % one element for each PUSCH or PDSCH
        nd = width(['newDataIndicator' t sfx]);
        ndi = bitget(v.(['newDataIndicator' t sfx]), nd:-1:1);
        w = width(['redundancyVersion' t sfx]) / nd;
        rv = zeros(1, nd);
        if w > 0, rv = mod(floor(v.(['redundancyVersion' t sfx]) ./ 2.^(w*(nd-1:-1:0))), 2^w); end
        if w == 1
            table = '1.2.3-1';
            if ismember(format, {'0_1','1_1'}), table = '1.1.2-34'; end
            rv = arrayfun(@(x) str2double(dciMeaning38212(table, x)), rv);
        end
    end
    function t = downlinkTable(d, hasField)      % an absent field means value 0 of the tables without suffix
        t = sprintf('1.2.2-%d', 6*d.dmrs_TypeEnh + 2*(d.dmrs_Type-1) + d.maxLength);
        if s.twoTciStates && hasField, t = [t 'A']; end
    end
    function p = ports(table, codewords, x)
        T = dciTables38212('antenna_ports');
        r = T(T.table == "7.3." + table & T.codewords == codewords & T.value == x, :);
        if isempty(r) || r.cdm_groups == 0, p = 'reserved';  return, end
        p = struct('cdmGroups',r.cdm_groups, 'ports',str2num(string(r.ports)), 'frontLoad',max(r.front_load,1), 'nscid',r.nscid); %#ok<ST2NM>
    end

    function uplink(b, sfx)
        tp = b.transformPrecoder;
        if present('transformPrecoderIndicator')
            tp = v.transformPrecoderIndicator == 0;
            text = {'enabled','disabled'};  m.transformPrecoderIndicator = text{2-tp};
        end
        scheme = 'none';  if isfield(b, 'multipanelScheme'), scheme = b.multipanelScheme; end
        set = 0;                                       % 0, 1: first, second SRS resource set. 2, 3: both
        if present('srsResourceSetIndicator')
            set = v.srsResourceSetIndicator;  m.srsResourceSetIndicator = dciMeaning38212('1.1.2-36', set);
        elseif numel(b.nSRS) == 2 && b.sTx_2Panel
            set = b.coresetPoolIndex;
        end
        both = set >= 2;  sdm = strcmp(scheme,'SDM') && set == 2;
        % SRS resources, and the number of layers they give without a codebook
        layers = 1;
        N = b.nSRS(min(1 + (set == 1), end));
        if strcmp(b.txConfig, 'nonCodebook')
            [~, ~, L, L2] = dciWidthSri(b);
            x = sriRow(N, L, get('srsResourceIndicator', sfx), 0);
            m.(['srsResourceIndicator' sfx]) = x;
            if ~ischar(x), layers = x.layers; else, layers = NaN; end
            first = layers;  if strcmp(scheme,'SDM'), first = 0; end   % otherwise the second one has the same number
            if both
                x = sriRow(b.nSRS(2), L2, v.secondSrsResourceIndicator, first);
                m.secondSrsResourceIndicator = x;
                if sdm && ~ischar(x), layers = layers + x.layers; elseif ischar(x), layers = NaN; end
            end
        elseif strcmp(b.txConfig, 'codebook')
            m.(['srsResourceIndicator' sfx]) = struct('layers',[], 'sri',get('srsResourceIndicator', sfx));
            if get('srsResourceIndicator', sfx) >= N, m.(['srsResourceIndicator' sfx]) = 'reserved'; end
            if both
                m.secondSrsResourceIndicator = struct('layers',[], 'sri',v.secondSrsResourceIndicator);
                if v.secondSrsResourceIndicator >= b.nSRS(2), m.secondSrsResourceIndicator = 'reserved'; end
            end
            q = b;
            if any(s.srsPorts), q.nrofSRS_Ports = s.srsPorts; end
            if set == 1, q.nrofSRS_Ports = q.nrofSRS_Ports(end); end
            x = tpmiRow(limit(q, 1), false, tp, get('precodingInformationAndNumberOfLayers', sfx), 0);
            m.(['precodingInformationAndNumberOfLayers' sfx]) = x;
            if ~ischar(x), layers = x.layers; else, layers = NaN; end
            first = layers;  if strcmp(scheme,'SDM'), first = 0; end
            if both
                x = tpmiRow(limit(q, 2), true, tp, v.secondPrecodingInformation, first);
                m.secondPrecodingInformation = x;
                if sdm && ~ischar(x), layers = layers + x.layers; elseif ischar(x), layers = NaN; end
            end
        end
        if tp
            t = sprintf('1.1.2-%d', 5 + b.dmrs.maxLength);  if s.pi2BPSK, t = [t 'A']; end
        elseif isnan(layers)
            m.(['antennaPorts' sfx]) = 'reserved';  return
        else
            t = uplinkTable(b.dmrs, layers, strcmp(scheme,'SDM'));
        end
        m.(['antennaPorts' sfx]) = ports(t, 1, get('antennaPorts', sfx));
        if ~tp, ptrs(b, sfx, set, scheme); end
        if present('ulSchIndicator')
            text = {'no UL-SCH','UL-SCH'};  m.ulSchIndicator = text{1 + v.ulSchIndicator};
        end
    end
    function q = limit(q, k)                           % ranks possible with the ports of the indicated resource
        p = q.nrofSRS_Ports(min(k, end));
        for n_ = {'maxRank','maxRankSDM','maxRankSFN'}
            if isfield(q, n_{1}), q.(n_{1}) = min(q.(n_{1}), p); end
        end
    end
    function x = sriRow(N, L, value, only)             % only: number of layers known from the first indicator
        T = dciTables38212('sri');  L = min(L, N);
        if isnan(only), x = 'reserved';  return
        elseif N == 1, x = struct('layers',1, 'sri',0);  return
        elseif only > 0
            assert(N <= 4, 'dci:value', 'no table for a second SRS resource set with more than 4 resources');
            t = {'28','29A','30A','31A'};  t = t{only};
        elseif N <= 4, t = {'28','29','30','31'};  t = t{L};
        else, t = {'28A','29B','30B','31B','31C','31D','31E','31F'};  t = t{L};
        end
        r = T(T.table == "7.3.1.1.2-" + t & T.nsrs == N & T.value == value, :);
        if only > 0, r = r(r.layers == only, :); end
        if isempty(r) || ismissing(string(r.sris)) || strlength(string(r.sris)) == 0, x = 'reserved';  return, end
        x = struct('layers',r.layers, 'sri',str2num(string(r.sris))); %#ok<ST2NM>
    end
    function x = tpmiRow(q, second, tp, value, only)
        [~, t, column] = dciWidthPrecoding(q, second, tp);
        if isnan(only), x = 'reserved';  return, end
        if isempty(t), x = struct('layers',1, 'tpmi',0);  return, end     % one antenna port
        if ismember(t, {'5B','5C'}), column = 1 + strcmp(s.codebook1, 'ng1n2n2'); end
        T = dciTables38212('precoding');
        r = T(T.table == "7.3.1.1.2-" + t & T.column == column & T.value == value, :);
        if only > 0 && height(r) > 1, r = r(r.layers == only, :); end
        if isempty(r) || r.tpmi < 0, x = 'reserved'; else, x = struct('layers',r.layers, 'tpmi',r.tpmi); end
    end
    function ptrs(b, sfx, set, scheme)
        name = ['ptrsDmrsAssociation' sfx];
        if ~present(name), return, end
        x = v.(name);  both = set >= 2;  two = b.PTRS_UplinkConfig == 2;
        layers = max(b.maxRank, b.maxMIMO_Layers);  three = max(b.nrofSRS_Ports) == 3;
        pair = @(t, w) {dciMeaning38212(t, floor(x/2^w), 1), dciMeaning38212(t, mod(x,2^w), 2)};
        if strcmp(scheme,'SDM') && set == 2
            if b.maxNrofPorts_SDM == 2, m.(name) = pair('1.1.2-25A', 1); else, m.(name) = dciMeaning38212('1.1.2-25', x); end
        elseif both && layers == 2 && strcmp(scheme,'none') && ~(three && two)
            m.(name) = pair('1.1.2-25A', 1);
        elseif layers > 4 && ~present('srsResourceSetIndicator') && strcmp(scheme,'none')
            if two, m.(name) = pair('1.1.2-26A', 2); else, m.(name) = dciMeaning38212('1.1.2-25B', x); end
        else
            m.(name) = plain(x);
            if both && present('secondPtrsDmrsAssociation')
                m.secondPtrsDmrsAssociation = plain(v.secondPtrsDmrsAssociation);
            end
        end
        function t = plain(x)
            if ~two, t = dciMeaning38212('1.1.2-25', x);
            elseif three, t = dciMeaning38212('1.1.2-26B', x);
            else, t = {dciMeaning38212('1.1.2-26', floor(x/2), 1), dciMeaning38212('1.1.2-26', mod(x,2), 2)};
            end
        end
    end
end

function t = uplinkTable(d, rank, sdm)
%First table is for rank 1. Letters continue the numbering of V15 where no number was free.
high = {{'15A','15B','15C','15D'}, {'19A','19B'}, {'23A','23B','23C','23D'}};
if d.dmrs_TypeEnh
    first = 38 + 16*(d.dmrs_Type-1) + 8*(d.maxLength-1);
    t = sprintf('%d', first + rank - 1);
else
    first = 4*(2*(d.dmrs_Type-1) + d.maxLength) + 4;
    t = sprintf('%d', first + rank - 1);
    k = 2*(d.dmrs_Type-1) + d.maxLength - 1;
    if rank > 4
        assert(k > 0 && rank-4 <= numel(high{k}), 'dci:value', 'no antenna port table for rank %d with this DMRS configuration', rank);
        t = high{k}{rank-4};
    end
end
if rank == 3 && sdm, t = [t 'A']; end
t = ['1.1.2-' t];
end
