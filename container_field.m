function h=container_field(c,f,mesh)
% Full vector linear viscoelastic response of bonded finite cylinder.
% Coordinates: z=0 at top, z=H at bottom. exp(-i*omega*t) convention.
% u = w + A*e_z; w=0 on moving bonded faces, ur=0 on symmetry axis.
% Free top is a natural zero-traction boundary unless a bonded lid is chosen.
if nargin<3, mesh=container_mesh(c); end
assert(c.containerAmplitude>0 && c.rho>0 && c.bulk>0 && f>0);
p=axisym_properties(c,f); omega=2*pi*f;
D=p.G*mesh.Kd+c.bulk*mesh.Kv-c.rho*omega^2*mesh.M;
force=c.rho*omega^2*c.containerAmplitude*(mesh.M*mesh.translation);
w=complex(zeros(size(force))); free=mesh.free;
w(free)=D(free,free)\force(free);
assert(all(isfinite(w)),'Container solve failed; revise geometry, frequency or loss.');
u=w+c.containerAmplitude*mesh.translation;
h.ur=reshape(u(1:2:end),numel(mesh.z),numel(mesh.r));
h.uz=reshape(u(2:2:end),numel(mesh.z),numel(mesh.r));
h.relativez=reshape(w(2:2:end),numel(mesh.z),numel(mesh.r));
h.r=mesh.r; h.z=mesh.z; h.properties=p;
h.relativeResidual=norm(D(free,free)*w(free)-force(free))/max(norm(force(free)),realmin);
% Positive dissipation for passive Gc=G'-iG'', independent of rigid motion.
h.dissipatedPower=omega*(-imag(p.G))*real(w'*mesh.Kd*w)/2;
h.solver=mesh.solver;
end
