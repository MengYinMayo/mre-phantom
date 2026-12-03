function s=axisym_simulate(c)
% Cache frequency fields; phase/time/depth changes need NO new wave solve.
container=axisym_is_container(c);
if container, c.sourceMode='Vibrating rigid container'; end
if strcmp(c.excitation,'Harmonic')
    s.frequency=c.f0; s.coefficient=1; s.duration=1/c.f0;
    s.driveTime=linspace(0,1/c.f0,129); s.drive=cos(2*pi*c.f0*s.driveTime);
else
    N=256; fs=8*c.f0; t=(0:N-1)/fs;
    start=2/c.f0; duration=c.burstCycles/c.f0;
    a=(t-start)/duration; env=zeros(size(t)); inside=a>=0 & a<=1;
    env(inside)=sin(pi*a(inside)).^2;
    drive=env.*(sin(2*pi*c.f0*t)+.45*sin(2*pi*1.5*c.f0*t)+.25*sin(2*pi*2*c.f0*t));
    drive=drive-mean(drive); C=conj(fft(drive))/N;
    f=(0:N-1)*fs/N; bins=find(f>0 & f<=2.5*c.f0);
    s.frequency=f(bins); s.coefficient=2*C(bins);
    d=real(exp(-2i*pi*t(:)*s.frequency)*s.coefficient(:));
    s.coefficient=s.coefficient/max(abs(d)); s.drive=d'/max(abs(d));
    s.driveTime=t; s.duration=t(end);
end
% Sample the shortest retained shear wavelength with at least eight points.
pp=axisym_properties(c,s.frequency); points=8;
if container, points=c.containerPointsPerWavelength; end
spacing=min(pp.wavelength)/points;
c.nr=max(c.nr,ceil(c.radius/spacing)+1); c.nz=max(c.nz,ceil(c.height/spacing)+1);
assert(c.nr*c.nz*numel(s.frequency)<6e6, ...
    'This combination exceeds the interactive memory limit at 8 points/wavelength. Reduce the frequency or phantom dimensions.');
s.config=c;
if container
    if ~isempty(c.progress), c.progress(0,numel(s.frequency)); end
    s.config.sourceProfile='Bonded rigid sidewall and bottom; prescribed axial displacement';
    mesh=container_mesh(c);
    s.solver=mesh.solver;
    s.containerDisplacement=c.containerAmplitude*ones(size(s.frequency));
end
for j=1:numel(s.frequency)
    if ~isempty(c.progress), c.progress(j,numel(s.frequency)); end
    if container
        h=container_field(c,s.frequency(j),mesh);
        s.relativez(:,:,j)=h.relativez;
        s.relativeResidual(j)=h.relativeResidual;
        s.dissipatedPower(j)=h.dissipatedPower;
    else
        h=axisym_field(c,s.frequency(j));
        s.sr(:,:,j)=h.sr; s.sz(:,:,j)=h.sz;
        s.slowr(:,:,j)=h.slowr; s.slowz(:,:,j)=h.slowz;
    end
    s.ur(:,:,j)=h.ur; s.uz(:,:,j)=h.uz;
end
s.r=h.r; s.z=h.z; s.properties=axisym_properties(c);
s.config.progress=[];
end
