function c = dciCrc38212(a, rnti)
%dciCrc38212 CRC attachment for DCI, TS 38.212 clause 7.3.2
%   a: A-by-1 payload bits, A >= 12.  rnti: 0..65535
%   c: [a; 24 parity bits], the last 16 are xored with the RNTI, MSB first. Input of the polar encoder.
assert(numel(a) >= 12, 'dci:size', 'pad the DCI to 12 bits first, see dciPad38212');
c = crc38212(a, '24C', true);
c(end-15:end) = xor(c(end-15:end), bitget(rnti, 16:-1:1).');
end
