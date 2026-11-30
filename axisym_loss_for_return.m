function Gpp=axisym_loss_for_return(c,target)
% Lowest Gpp achieving a plane shear round-trip amplitude factor <= target.
% At fixed G', alpha is maximal at G''/G'=sqrt(3); do NOT assume monotonic
% alpha for arbitrarily large loss. This does not model wall reflections.
assert(target>0 && target<1 && c.radius>c.sourceRadius);
L=min(c.height,c.radius-c.sourceRadius);
required=-log(target)/(2*L);
alpha=@(r) imag(2*pi*c.f0*sqrt(c.rho/(c.Gp*(1-1i*r))));
if alpha(sqrt(3))<required
    error('The 1%% shear-return target needs a larger phantom at this G'' and frequency; increasing loss alone cannot reach it.');
end
r=fzero(@(q)alpha(q)-required,[0 sqrt(3)]);
Gpp=c.Gp*r;
end
