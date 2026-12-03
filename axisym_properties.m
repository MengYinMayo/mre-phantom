function p=axisym_properties(c,f)
% exp(-i*w*t); Gpp reported POSITIVE, passive complex G has negative imag.
if nargin<2, f=c.f0; end
switch c.model
    case 'Kelvin-Voigt'
        G=c.Gp-1i*c.Gpp*f/c.f0;
    case 'Springpot'
        a=2/pi*atan(c.Gpp/c.Gp);
        G=c.Gp/cos(pi*a/2)*(-1i*f/c.f0).^a;
    otherwise
        error('Unsupported material model');
end
p.G=G; p.k=2*pi*f.*sqrt(c.rho./G);
p.alpha=imag(p.k); p.speed=2*pi*f./real(p.k);
p.wavelength=2*pi./real(p.k); p.decayLength=1./p.alpha;
p.lossTangent=-imag(G)./real(G);
p.dampingRatio=p.lossTangent/2; % equivalent harmonic damping, not ring-down fit
p.lossAngle=atan(p.lossTangent)*180/pi;
p.viscosity=-imag(G)./(2*pi*f); % equivalent eta; constant only for KV
p.clearance=min(c.height,c.radius-c.sourceRadius);
p.roundTrip=exp(-2*p.alpha*p.clearance);
p.requiredClearance=log(100)./(2*p.alpha); % 1% AMPLITUDE, unit reflection
if axisym_is_container(c)
    % The half-space disk-to-wall estimate does not describe a driven wall.
    p.clearance=NaN; p.roundTrip=NaN(size(p.alpha)); p.requiredClearance=NaN(size(p.alpha));
end
end
