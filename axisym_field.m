function h=axisym_field(c,f)
% Axisymmetric elastodynamic half-space: circular normal traction on z=0.
% Cylindrical observation region has an identical matched exterior: NO rigid
% container interfaces. The physical free top surface and Rayleigh response
% ARE included. This is a 3D axisymmetric solution, not a rotated 2D strip.
% Smooth drum-like traction p(r)=p0*(1-(r/a)^2)^2 inside a, zero outside.
% Both pressure and radial slope vanish at rim; this is not a clamped-contact
% displacement boundary condition or a coupled membrane dynamics model.
% 2D inverse Fourier angular integral gives J0 for uz and i*J1 for ur.
assert(c.Gp>0 && c.Gpp>0 && f>0 && c.rho>0);
assert(c.sourceRadius<c.radius,'Source must fit within cylinder.');
assert(c.height>0 && c.sourceRadius>0 && c.refinement>=1);
p=axisym_properties(c,f); G=p.G; ks=p.k;
kp=2*pi*f*sqrt(c.rho/(c.bulk+4*G/3));
r=linspace(0,c.radius,c.nr); z=linspace(0,c.height,c.nz)';
% Nonuniform quadrature resolves spatial oscillations, P/S branch regions,
% and the narrow Rayleigh peak. No lateral periodic driver replicas.
kmax=max(120/c.sourceRadius,4*abs(ks))*c.refinement;
dk=min(pi/(8*max(c.radius,c.height)),max(real(ks)/45,0.5))/c.refinement;
base=0:dk:kmax;
fineStep=max(imag(ks)/8,1e-12)/c.refinement;
assert(.65*real(ks)/fineStep+numel(base)<100000, ...
    'Loss is too low for the interactive quadrature limit. Increase loss or use a specialized low-loss solver.');
fine=max(0,.75*real(ks)):fineStep:min(kmax,1.4*real(ks));
low=linspace(0,max(5*abs(kp),dk),101*c.refinement);
k=unique([base fine low kmax]);
assert(numel(k)<100000,'Very low damping needs too many quadrature points. Increase loss modulus.');
qS=sqrt(ks^2-k.^2); qP=sqrt(kp^2-k.^2);
qS(imag(qS)<0)=-qS(imag(qS)<0); qP(imag(qP)<0)=-qP(imag(qP)<0);
% Exact Hankel transform: 16*pi*p0*a^2*J3(ka)/(ka)^3.
x=k*c.sourceRadius; shape=zeros(size(x)); small=abs(x)<.01;
shape(small)=1-x(small).^2/16+x(small).^4/640;
shape(~small)=48*besselj(3,x(~small))./x(~small).^3;
P=(pi*c.pressure*c.sourceRadius^2/3)*shape;
B=ks^2-2*k.^2; D=B.^2+4*k.^2.*qP.*qS;
phi=P.*B./(G*D); psi=2*k.*qP.*P./(G*D);
ep=exp(1i*z*qP); es=exp(1i*z*qS);
% Trapezoid weights for a nonuniform radial-wavenumber grid.
wk=[(k(2)-k(1))/2 (k(3:end)-k(1:end-2))/2 (k(end)-k(end-1))/2];
w=wk.*k/(2*pi);
J0=besselj(0,k(:)*r); J1=besselj(1,k(:)*r);
h.sr=(qS.*psi.*es.*w)*J1;
h.sz=(1i*k.*psi.*es.*w)*J0;
h.ur=h.sr+(-k.*phi.*ep.*w)*J1;
h.uz=h.sz+(1i*qP.*phi.*ep.*w)*J0;
% Suppress radiating P plane waves only. Retain evanescent P contributions:
% together with SV these are needed for Rayleigh polarization at the surface.
% For this nearly lossless bulk modulus, k > real(kP) is the evanescent band.
evanescentP=double(k>real(kp));
h.slowr=h.sr+(-k.*phi.*ep.*w.*evanescentP)*J1;
h.slowz=h.sz+(1i*qP.*phi.*ep.*w.*evanescentP)*J0;
h.fastPr=h.ur-h.slowr; h.fastPz=h.uz-h.slowz;
h.r=r; h.z=z; h.properties=p; h.points=numel(k);
tx=G*(-2*k.*qP.*phi+B.*psi);
tz=-G*(B.*phi+2*k.*qS.*psi);
h.tractionResidual=max([abs(tx) abs(tz+P)])/max(abs(P));
h.surfacePressure=(P.*w)*J0;
h.targetPressure=c.pressure*max(0,1-(r/c.sourceRadius).^2).^2;
end
