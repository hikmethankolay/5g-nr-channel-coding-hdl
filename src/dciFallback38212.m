function d = dciFallback38212(bwp, ul, dl)
%dciFallback38212 DCI formats 0_0 and 1_0 for all bandwidth part sizes that clause 7.3.1.0 prescribes
%   bwp: sizes in resource blocks: .initialUL .activeUL .initialDL .activeDL .coreset0 (0: not configured)
%        for a supplementary uplink also .initialUL_sul .activeUL_sul
%   ul, dl: other configuration of dciFormat0_0 and dciFormat1_0, without nRB, commonSearchSpace and the
%        supplementary uplink fields (default: none)
%   d: css0_0, css1_0, uss0_0, uss1_0, ini0_0, ini1_0 and the _sul variants, input of dciSizeAlign38212.
%      Remove what is not monitored.
if nargin < 2, ul = struct; end
if nargin < 3, dl = struct; end
common = bwp.coreset0;  if common == 0, common = bwp.initialDL; end
%      name   uplink size    downlink size  common search space
rows = {'css', 'initialUL',  common,        true              % step 0
        'uss', 'activeUL',   bwp.activeDL,  false             % step 1
        'ini', 'initialUL',  common,        false};           % step 4A
for r = rows.'
    dl.nRB = r{3};  dl.commonSearchSpace = r{4};
    f = dciFormat1_0(dl);
    d.([r{1} '1_0']) = f;
    ul.commonSearchSpace = r{4};
    ul.supplementaryUplink = isfield(bwp, 'activeUL_sul');
    ul.sizeFormat1_0 = sum([f{:,2}]);
    ul.nRB = bwp.(r{2});
    d.([r{1} '0_0']) = dciFormat0_0(ul);
    if ul.supplementaryUplink
        ul.nRB = bwp.([r{2} '_sul']);
        d.([r{1} '0_0_sul']) = dciFormat0_0(ul);
    end
end
end
