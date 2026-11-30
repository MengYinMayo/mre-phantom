function G = mre_modulus(f,c,r)
% exp(-i*w*t) convention: passive modulus has NEGATIVE imaginary part.
switch lower(c.model)
    case 'kelvin-voigt'
        G = c.Gref*(1-1i*r*f/c.fref);
    case 'springpot'
        a = 2/pi*atan(r);
        G = c.Gref/cos(pi*a/2)*(-1i*f/c.fref).^a;
    otherwise
        error('Unknown model: %s',c.model);
end
end
