function w = dciWidthAntennaPorts(dmrs, link)
%dciWidthAntennaPorts Width of the antenna port(s) field, the size of the tables it points to
%   dmrs: see dciWidthDefaults. Two elements = mapping types A and B, the wider one counts
%   link: 'DL'     Tables 7.3.1.2.2-1 to -4A (type 1, 2) and -7 to -10A (dmrs-TypeEnh)
%         'UL'     Tables 7.3.1.1.2-8 to -23D and -38 to -69, transform precoder disabled
%         'UL-TP'  Tables 7.3.1.1.2-6 to -7A, transform precoder enabled. These exist for type 1 only
w = 0;
for k = 1:numel(dmrs)
    d = dciConfig38212(dmrs(k), struct('dmrs_Type',1, 'maxLength',1, 'dmrs_TypeEnh',false));
    assert(ismember(d.dmrs_Type,[1 2]) && ismember(d.maxLength,[1 2]), 'dci:config', 'dmrs_Type and maxLength are 1 or 2');
    switch link
        case 'UL-TP', t = [2 4; 2 4];
        case 'UL',    t = [3 4; 4 5] + d.dmrs_TypeEnh;
        case 'DL',    t = [4 5; 5 6] + d.dmrs_TypeEnh*[1 2; 1 2];
    end
    w = max(w, t(d.dmrs_Type, d.maxLength));           % row = type, column = maxLength
end
end
