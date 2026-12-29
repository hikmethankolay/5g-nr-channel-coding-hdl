function a = addr10(x)
%addr10 Low 10 bits of a uint16 as a memory address
%#codegen
a = bitsliceget(fi(x,0,16,0), 10, 1);
end
