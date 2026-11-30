function results = run_mre_demo(c)
% RUN_MRE_DEMO Harmonic and short multitone vector wave fields.
% c=mre_defaults; c.Gref=5000; c.model='springpot'; run_mre_demo(c)
if nargin==0, c=mre_defaults; end
assert(c.fs>2*c.maxFrequency && mod(c.Nt,2)==0);
assert(numel(c.tones)==numel(c.weights));
assert(all(c.lossRatios>0) && all(c.tones<c.maxFrequency));
if ~exist(c.outputDir,'dir'), mkdir(c.outputDir); end
t=(0:c.Nt-1)/c.fs;
u=(t-c.burstStart)/c.burstDuration; env=zeros(size(t));
inside=u>=0 & u<=1; env(inside)=sin(pi*u(inside)).^2;
s=env.*sum(c.weights(:).*sin(2*pi*c.tones(:).*t),1);
s=s-mean(s); s=s/max(abs(s));
% Fourier coefficients for exp(-i*w*t). DC omitted, Nyquist omitted.
C=conj(fft(s))/c.Nt; f=(0:c.Nt-1)*c.fs/c.Nt;
bins=find(f>0 & f<=c.maxFrequency);
sBand=2*real(C(bins)*exp(-2i*pi*f(bins)'.*t));
% Normalize band-limited pulse to the same peak traction as harmonic drive.
normFactor=max(abs(sBand)); C=C/normFactor; sBand=sBand/normFactor;
results.config=c; results.t=t; results.drive=sBand;
results.driveSquaredIntegral=trapz(t,sBand.^2)*c.pressure^2;
results.note='Equal peak traction, NOT equal energy or acquisition time.';
nf=numel(c.frameTimes); nr=numel(c.lossRatios);
for j=1:nr
    r=c.lossRatios(j); fprintf('Loss ratio %.3f: harmonic and %d frequency bins\n',r,numel(bins));
    h=mre_field(c.fref,c,r); results.harmonic(j)=h;
    if strcmpi(c.view,'shear'), hx=h.sx; hz=h.sz; else, hx=h.ux; hz=h.uz; end
    results.harmonicX(:,:,:,j)=real(hx.*reshape(exp(-2i*pi*c.fref*c.frameTimes),1,1,[]));
    results.harmonicZ(:,:,:,j)=real(hz.*reshape(exp(-2i*pi*c.fref*c.frameTimes),1,1,[]));
    ax=zeros(numel(h.z),numel(h.x),nf); az=ax;
    for b=bins
        hb=mre_field(f(b),c,r);
        if strcmpi(c.view,'shear'), vx=hb.sx; vz=hb.sz; else, vx=hb.ux; vz=hb.uz; end
        phase=reshape(2*C(b)*exp(-2i*pi*f(b)*c.frameTimes),1,1,[]);
        ax=ax+real(vx.*phase); az=az+real(vz.*phase);
    end
    results.transientX(:,:,:,j)=ax; results.transientZ(:,:,:,j)=az;
end
results.x=h.x; results.z=h.z;
save(fullfile(c.outputDir,'simulation.mat'),'results','-v7.3');
mre_plots(results);
fprintf('Saved figures, animations and simulation.mat in %s\n',c.outputDir);
end
