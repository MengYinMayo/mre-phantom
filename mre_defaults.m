function c = mre_defaults
% Base MATLAB only. SI units except explicitly labelled fields.
c.Gref = 3000;                 % STORAGE modulus G' at fref, Pa
c.lossRatios = [0.05 0.10 0.30]; % G''/G' at fref; illustrative, not diagnoses
c.fref = 60;
c.model = 'kelvin-voigt';       % or 'springpot'
c.rho = 1000;
c.bulk = 2.25e9;               % elastic bulk modulus, Pa
c.driverWidth = 0.03;          % infinite out-of-plane strip, m
c.pressure = 1;                % prescribed peak normal traction, Pa
c.dx = 0.001;
c.Nx = 2048;                   % padded periodic width 2.048 m
c.xView = 0.10; c.zMax = 0.10; c.dz = 0.002;
c.fs = 600; c.Nt = 600;        % 1 s periodic record; transient ends early
c.burstDuration = 0.12; c.burstStart = 0.05;
c.tones = [30 60 90 120]; c.weights = [1 0.6 0.35 0.2];
c.maxFrequency = 180;          % band-limited synthesis
c.frameTimes = 0:0.004:0.35;
c.view = 'total';              % total or shear (SV potential contribution)
c.makeGif = true;
c.outputDir = fullfile(fileparts(mfilename('fullpath')),'output');
end
