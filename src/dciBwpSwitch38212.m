function [u, fields, cfg] = dciBwpSwitch38212(format, v, active, indicated)
%dciBwpSwitch38212 Field values when the DCI indicates another bandwidth part (TS 38.213 clause 12, V20.0.0)
%   format   : '0_1', '0_2', '0_3', '1_1', '1_2' or '1_3'
%   v        : values as received, unpacked with the fields of the active bandwidth part
%   active, indicated: configurations for the active bandwidth part, which gives the size of the DCI, and for the
%              one that the bandwidth part indicator selects. For 0_3 and 1_3 replace only the parameters of cells that
%              have a bandwidth part with that number.
%   u, fields: values and field list for the indicated bandwidth part, cfg: its configuration with defaults
%   A field that is too short gets zeros in front, one that is too long keeps its LSBs. Fields that the UE must ignore
%   or treat as absent get width 0 in 'fields'.
%   The rule "dynamicSwitch: resource allocation type 0 if the received field is shorter" needs no code: the first bit
%   is the type, and the zeros in front make it 0.
build = str2func(['dciFormat' format]);
[fa, ca] = build(active);  [fields, cfg] = build(indicated);
wa = containers.Map(fa(:,1), fa(:,2));
u = struct;
for k = 1:size(fields,1)
    name = fields{k,1};  w = fields{k,2};  x = 0;  wOld = 0;
    if isKey(wa, name), wOld = wa(name);  x = v.(name); end
    if strcmp(name, 'padding'), x = 0; end
    [base, cell_] = splitName(name);
    a = ca;  b = cfg;
    if cell_ > 0, a = ca.cells(cell_);  b = cfg.cells(cell_); end
    if strcmp(base, 'frequencyDomainResourceAssignment') && interlaced(a) && interlaced(b)
        Ya = nextpow2(a.nRBset*(a.nRBset+1)/2);  Yb = nextpow2(b.nRBset*(b.nRBset+1)/2);
        x = mod(floor(x/2^Ya), 2^(w-Yb))*2^Yb + mod(mod(x, 2^Ya), 2^Yb);     % interlaces and RB sets on their own
    end
    if endsWith(base, '2') && wOld == 0                % transport block 2 is ignored
        w = 0;
    elseif ismember(base, {'ptrsDmrsAssociation','secondPtrsDmrsAssociation'}) && wOld == 0
        w = 0;
    elseif strcmp(base, 'transmissionConfigurationIndication')
        w = wOld;                                      % present or not as for the CORESET of this DCI
    end
    fields{k,2} = w;
    u.(name) = mod(x, 2^w);
end
end
function t = interlaced(c), t = isfield(c,'useInterlacePUCCH_PUSCH') && c.useInterlacePUCCH_PUSCH; end
function [base, k] = splitName(name)
t = regexp(name, '^(.*)_(\d+)$', 'tokens', 'once');
if isempty(t), base = name;  k = 0; else, base = t{1};  k = str2double(t{2}); end
end
