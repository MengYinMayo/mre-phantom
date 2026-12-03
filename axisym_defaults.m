function c=axisym_defaults
% SI units; Gp and Gpp are specified at f0.
c.f0=60; c.Gp=3000; c.Gpp=300; c.rho=1000; c.bulk=2.25e9;
c.radius=.125; c.height=.20; c.sourceRadius=.015;
c.pressure=10; % center peak pressure of smooth, zero-rim drum-like load
c.sourceProfile='Smooth zero-rim: (1-(r/a)^2)^2';
c.nr=81; c.nz=61; c.refinement=1;
c.model='Kelvin-Voigt'; c.excitation='Harmonic';
c.burstCycles=4; c.progress=[];
c.sourceMode='Vibrating rigid container';
c.containerAmplitude=10e-6; % peak axial container displacement, not gun stroke
c.containerTop='Bonded lid';
c.containerPointsPerWavelength=12;
end
