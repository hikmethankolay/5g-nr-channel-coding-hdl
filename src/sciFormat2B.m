function fields = sciFormat2B()
%sciFormat2B Fields of SCI format 2-B, TS 38.212 clause 8.4.1.2. No field depends on configuration.
fields = {
    'harqProcessNumber',              4
    'newDataIndicator',               1
    'redundancyVersion',              2
    'sourceID',                       8
    'destinationID',                  16
    'harqFeedbackEnabled',            1
    'zoneID',                         12
    'communicationRangeRequirement',  4};
end
