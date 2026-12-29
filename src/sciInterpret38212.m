function m = sciInterpret38212(format, v, cfg)
%sciInterpret38212 Meaning of the SCI field values that TS 38.212 clause 8 itself defines
%   format: "1-A", "1-B", "2-A", "2-B", "2-C" or "2-D".  v: values from unpackFields38212
%   cfg: the configuration given to the format function. For 1-A, sl_BetaOffsets2ndSCI is used if present
%   Values that the clause reserves give "reserved". Fields defined in other specifications are left out.
if nargin < 3, cfg = struct; end
structure = isfield(cfg, 'sl_TransmissionStructureForPSCCHandPSSCH');
m = struct;
if isfield(v, 'priority'), m.priority = v.priority + 1; end                     % '000' is priority 1
if isfield(v, 'redundancyVersion'), m.redundancyVersion = v.redundancyVersion; end  % Table 7.3.1.1.1-2
switch format
    case "1-A"
        names = ["2-A" "2-B" "2-C" "2-D"];                                      % Table 8.3.1.1-1
        if structure
            names([2 4]) = "reserved";
            if v.cotSharingFlag == 1, names(3) = "reserved"; end
        end
        m.secondStageSciFormat = names(v.secondStageSciFormat + 1);
        if isfield(cfg, 'sl_BetaOffsets2ndSCI')                                 % Table 8.3.1.1-2
            m.betaOffsetIndex = cfg.sl_BetaOffsets2ndSCI(v.betaOffsetIndicator + 1);
            beta = [1.125 1.25 1.375 1.625 1.75 2 2.25 2.5 2.875 3.125 3.5 4 5 6.25 8 10 12.625 15.875 20];
            m.betaOffset = "reserved";                                          % TS 38.213 table 9.3-2
            if m.betaOffsetIndex <= 18, m.betaOffset = beta(m.betaOffsetIndex + 1); end
        end
        m.antennaPorts = 1000:1000+v.numberOfDmrsPort;                          % Table 8.3.1.1-3
        m.canReceiveConflictInformation = v.conflictInformationReceiverFlag == 1;
    case "1-B"
        names = ["broadcast" "groupcast" "unicast" "reserved"];                 % Table 8.3.1.2-1
        m.castType = names(v.castTypeIndicator + 1);
    case "2-A"
        names = ["broadcast" "groupcast ACK/NACK" "unicast" "groupcast NACK only"];  % Table 8.4.1.1-1
        if structure, names(4) = "reserved"; end
        m.castType = names(v.castTypeIndicator + 1);
        if isfield(v, 'capc')
            m.capc = v.capc + 1;
            m.cotSharingCastType = names(v.cotSharingCastType + 1);
            m.cotSharingDestinationID = mod(v.cotSharingAdditionalID, 2^16);
            m.cotSharingSourceID = floor(v.cotSharingAdditionalID / 2^16);
            if v.cotSharingCastType <= 1, m.cotSharingSourceID = "reserved"; end
        end
    case "2-B"
    case "2-C"
        names = ["providing" "requesting"];
        m.purpose = names(v.providingRequestingIndicator + 1);
        m.castType = "unicast";                                                 % the only use of this format
        names = ["preferred" "non-preferred"];
        determined = isfield(cfg, 'sl_DetermineResourceType') && cfg.sl_DetermineResourceType == "ueb";
        if v.providingRequestingIndicator == 0 || determined                    % otherwise the field is absent
            m.resourceSetType = names(v.resourceSetType + 1);
        end
    case "2-D"
        names = ["2-A" "2-B" "reserved" "reserved"];                            % Table 8.4.1.4-1
        m.embeddedSciFormat = names(v.embeddedSciFormat + 1);
        if v.embeddedSciFormat <= 1
            m.embedded = sciInterpret38212(m.embeddedSciFormat, v, cfg);
            if isfield(m, 'redundancyVersion'), m = rmfield(m, 'redundancyVersion'); end
        end
    otherwise
        error('sci:format', 'unknown SCI format %s', format);
end
end
