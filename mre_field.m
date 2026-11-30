function h = mre_field(f,c,r)
% Exact angular-spectrum solution of the homogeneous plane-strain half-space.
% z positive into medium; exp(i*kx*x+i*q*z-i*w*t).
% Boundary: sigma_xz=0, sigma_zz=-pressure*aperture.
% P and SV potentials satisfy outgoing/decaying conditions. Their sum
% includes the surface-wave response; SV alone is not a surface-wave filter.
assert(f>0 && r>0 && c.Gref>0,'Use positive f, loss ratio and modulus.');
assert(mod(c.Nx,2)==0,'Nx must be even.');
n=c.Nx; x=(-n/2:n/2-1)*c.dx; z=(0:c.dz:c.zMax)';
k=2*pi/[n*c.dx]*[0:n/2-1 -n/2:-1];
% Smooth 2 mm edge to avoid an unresolved traction discontinuity.
a=0.5*(tanh((x+c.driverWidth/2)/0.002)-tanh((x-c.driverWidth/2)/0.002));
P=fft(ifftshift(c.pressure*a));
w=2*pi*f; G=mre_modulus(f,c,r);
ks=w*sqrt(c.rho/G); kp=w*sqrt(c.rho/(c.bulk+4*G/3));
qs=sqrt(ks^2-k.^2); qp=sqrt(kp^2-k.^2);
qs(imag(qs)<0)=-qs(imag(qs)<0); qp(imag(qp)<0)=-qp(imag(qp)<0);
B=ks^2-2*k.^2; D=B.^2+4*k.^2.*qp.*qs;
phi=P.*B./(G*D); psi=2*k.*qp.*P./(G*D);
ep=exp(1i*z*qp); es=exp(1i*z*qs);
sx=-1i*qs.*psi.*es; sz=1i*k.*psi.*es;
px=1i*k.*phi.*ep; pz=1i*qp.*phi.*ep;
ix=abs(x)<=c.xView+eps;
toSpace=@(v) fftshift(ifft(v,[],2),2);
v=toSpace(sx); h.sx=v(:,ix); v=toSpace(sz); h.sz=v(:,ix);
v=toSpace(sx+px); h.ux=v(:,ix); v=toSpace(sz+pz); h.uz=v(:,ix);
h.x=x(ix); h.z=z; h.k=ks;
% Independent boundary residuals and divergence of the SV spectrum.
tx=G*(-2*k.*qp.*phi+B.*psi);
tz=-G*(B.*phi+2*k.*qs.*psi);
h.tractionResidual=max([abs(tx),abs(tz+P)])/max(abs(P));
h.shearDivergenceResidual=max(abs(k.*sx+qs.*sz),[],'all')/ ...
    max(max(abs(ks*sx),[],'all'),eps);
end
