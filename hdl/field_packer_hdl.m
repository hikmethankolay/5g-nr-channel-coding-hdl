function [in_ready, out_bit, out_valid, out_last] = field_packer_hdl(value, width, last, in_valid)
%field_packer_hdl Serializes control information fields, most significant bit first
%   value   : field value, right aligned; width: 0..32 bits (0 = absent field, takes one cycle)
%   last    : marks the last field of the message; it must have width > 0
%   Taken when in_valid && in_ready. out_last marks the last bit of the message.
%#codegen
persistent sr n l
if isempty(sr)
    sr = fi(0,0,32,0,hdlfimath);  n = uint8(0);  l = false;
end
out_valid = n ~= 0;
out_bit = out_valid && bitget(sr,32) == 1;
out_last = l && n == 1;
in_ready = n <= 1;                                % the next field follows without a gap
if in_ready
    n = uint8(0);  l = false;
    if in_valid
        n = width;  l = last;
        sr(:) = bitsll(value, fi(uint8(32) - width,0,6,0,hdlfimath));
    end
else
    n = n - 1;
    sr(:) = bitsll(sr,1);
end
end
