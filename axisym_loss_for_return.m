function Gpp=axisym_loss_for_return(c,target)
% Lowest Gpp achieving a plane shear round-trip amplitude factor <= target.
% At fixed G', alpha is maximal at G''/G'=sqrt(3); do NOT assume monotonic
% alpha for arbitrarily large loss. This does not model wall reflections.
assert(target>0 && target<1);
if axisym_is_container(c)
    assert(c.radius>0);
    L=c.radius; % ONLY a nominal wall-axis-wall radial travel distance / 2.
else
    assert(c.radius>c.sourceRadius);
    L=min(c.height,c.radius-c.sourceRadius);
end
required=-log(target)/(2*L);
alpha=@(r) imag(2*pi*c.f0*sqrt(c.rho/(c.Gp*(1-1i*r))));
% Never weaken an already sufficient material damping setting.
if alpha(c.Gpp/c.Gp)>=required, Gpp=c.Gpp; return; end
if alpha(sqrt(3))<required
    error('This shear attenuation target is unattainable by changing loss alone at the current size, storage modulus and frequency.');
end
r=fzero(@(q)alpha(q)-required,[0 sqrt(3)]);
Gpp=c.Gp*r;
end
