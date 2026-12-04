function report=validate_axisym(testGUI)
if nargin<1, testGUI=true; end
c=axisym_defaults; c.sourceMode='Top pressure disk'; p=axisym_properties(c);
% Cross-check the formulas found in the user's misc_160616_1d_loss_modulus.m.
% Their modulus is density-normalized (numerically kPa at rho=1000).
M=(c.Gp+1i*c.Gpp)/c.rho;
cs2=2*abs(M)^2/(real(M)+abs(M));
alpha=2*pi*c.f0*sqrt((abs(M)-real(M))/(2*abs(M)^2));
assert(abs(p.speed^2/cs2-1)<1e-12);
assert(abs(p.alpha/alpha-1)<1e-12);
ct=c; ct.Gpp=axisym_loss_for_return(c,.01); pt=axisym_properties(ct);
assert(abs(pt.roundTrip-.01)<1e-10);
h=axisym_field(c,c.f0);
assert(all(isfinite(h.slowz),'all'));
assert(norm(h.slowz-h.sz,'fro')>1e-3*norm(h.sz,'fro'), ...
    'Slow display must retain evanescent P displacement needed for surface polarization.');
assert(h.tractionResidual<1e-9);
assert(max(abs(h.ur(:,1)))<1e-15,'Radial displacement must vanish on axis.');
c2=c; c2.refinement=2; hf=axisym_field(c2,c2.f0);
err=norm([h.ur-hf.ur h.uz-hf.uz],'fro')/norm([hf.ur hf.uz],'fro');
assert(err<.01,'Quadrature refinement difference exceeds 1%%.');
% Smooth zero-rim profile has total load pi*a^2*p0/3.
loadRatio=trapz(h.r,2*pi*h.r.*h.surfacePressure)/(pi*c.sourceRadius^2*c.pressure/3);
assert(abs(loadRatio-1)<.02);
% Large source: recover the intended compact profile, including its rim.
large=c; large.sourceRadius=.06; large.nr=251;
hl=axisym_field(large,large.f0);
assert(max(abs(hl.surfacePressure-hl.targetPressure))/large.pressure<.002);
[~,rim]=min(abs(hl.r-large.sourceRadius));
assert(abs(hl.surfacePressure(rim))/large.pressure<.002);
large.refinement=2; hlf=axisym_field(large,large.f0);
largeErr=norm(hl.slowz-hlf.slowz,'fro')/norm(hlf.slowz,'fro');
assert(largeErr<.01,'Large-driver field has not converged.');
for Gp=[1000 20000]
    cc=c; cc.Gp=Gp; cc.Gpp=.1*Gp;
    hh=axisym_field(cc,cc.f0); assert(all(isfinite(hh.uz),'all'));
end
cc=c; cc.model='Springpot'; ps=axisym_properties(cc,cc.f0);
assert(abs(real(ps.G)-cc.Gp)<1e-8 && abs(-imag(ps.G)-cc.Gpp)<1e-8);
s=axisym_simulate(c); v=axisym_snapshot(s,.002,.03);
rec=axisym_recording(s,200,'Camera samples',.008);
assert(abs(rec.time-.010)<1e-12 && ~rec.aliasRisk);
assert(max(abs(diff(rec.times)-.005))<1e-12);
rec240=axisym_recording(s,240,'Camera samples',.008);
assert(abs(rec240.time-2/240)<1e-12 && rec240.nyquist==120);
assert(max(abs(diff(rec240.times)-1/240))<1e-12);
atLimit=axisym_recording(s,120,'Camera samples',0); assert(atLimit.aliasRisk);
phaseStep=axisym_recording(s,200,'MRE phase steps',.008);
assert(abs(phaseStep.time-.008)<1e-12 && ~phaseStep.camera);
% Known alias: a 120 Hz cosine sampled at 200 fps equals an 80 Hz cosine.
ts=(0:30)/200;
assert(max(abs(cos(2*pi*120*ts)-cos(2*pi*80*ts)))<1e-12);
assert(max(abs(v.sideHorizontal+fliplr(v.sideHorizontal)),[],'all')<1e-15);
assert(max(abs(v.sideAxial-fliplr(v.sideAxial)),[],'all')<1e-15);
% Rotation of in-plane vector preserves its radial magnitude at arbitrary angle.
theta=.73; ur=v.topRadial;
assert(max(abs(hypot(ur*cos(theta),ur*sin(theta))-abs(ur)))<1e-15);
cc=c; cc.nr=31; cc.nz=25; cc.excitation='Short multitone burst';
b=axisym_simulate(cc); vb=axisym_snapshot(b,.12,.02);
burstRec=axisym_recording(b,200,'Camera samples',.12); assert(burstRec.aliasRisk);
assert(all(isfinite(vb.sideAxial),'all'));
assert(abs(max(abs(b.drive))-1)<1e-12);
% Time padding sensitivity at selected times; longer period is not implicitly
% validated by this test. GUI model documents periodic transient limitations.
report=struct('tractionResidual',h.tractionResidual,'quadratureRelativeError',err, ...
    'integratedLoadRatio',loadRatio,'referenceAttenuation_Np_m',alpha,'burstFrequencyCount',numel(b.frequency));
if testGUI
    app=mre_phantom_app('on'); clean=onCleanup(@()app.Close()); %#ok<NASGU>
    app.Controls.method.Value='Top pressure disk'; app.Controls.method.ValueChangedFcn([],[]); app.Update();
    assert(~isempty(app.GetSimulation()));
    assert(strcmp(app.Controls.view.Value,'Shear (SV)'));
    assert(app.Controls.elevation.Value==25);
    app.Controls.fps.Value=120; app.Controls.fps.ValueChangedFcn([],[]);
    app.Controls.sampling.Value='MRE phase steps'; app.Controls.sampling.ValueChangedFcn([],[]);
    app.Controls.fps.Value=240; app.Controls.sampling.Value='Camera samples'; app.Controls.sampling.ValueChangedFcn([],[]);
    app.Controls.depth.Value=45; app.Render();
    app.Controls.Gp.Value=5; app.Controls.Gpp.Value=.7; app.Update();
    sg=app.GetSimulation(); assert(sg.config.Gp==5000 && sg.config.Gpp==700);
    app.Controls.topColor.Value='Radial u_r'; app.Render();
    app.Controls.view.Value='Shear (SV)'; app.Render();
    app.Controls.time.Value=25;
    app.Controls.time.ValueChangedFcn([],[]);
    app.Controls.play.ButtonPushedFcn([],[]); pause(.35); app.Controls.play.ButtonPushedFcn([],[]);
    originalLoss=app.Controls.Gpp.Value; app.Update();
    targetSim=app.GetSimulation(); assert(isfield(targetSim,'interference'));
    assert(strcmp(app.Controls.interference.Visible,'on') && ~isfield(app.Controls,'target'));
    assert(app.Controls.Gpp.Value==originalLoss);
    app.Controls.Gpp.ValueChangedFcn([],[]);
    assert(contains(strjoin(app.Controls.interference.Value),'pending')); app.Update();
    app.Controls.excitation.Value='Short multitone burst'; app.Update();
    burstSim=app.GetSimulation(); assert(numel(burstSim.frequency)==80);
    app.Controls.time.Value=30; app.Controls.time.ValueChangedFcn([],[]);
    app.Controls.save.ButtonPushedFcn([],[]);
    assert(contains(app.Controls.status.Text,'Saved data and panel'));
    app.Controls.excitation.Value='Harmonic';
    app.Controls.Gp.Value=3; app.Controls.Gpp.Value=.3; app.Update();
    app.Controls.view.Value='Slow: surface + shear'; app.Controls.topColor.Value='Axial u_z';
    app.Controls.depth.Value=30; app.Render(); drawnow; pause(1);
    out=fullfile(fileparts(mfilename('fullpath')),'output');
    exportapp(app.Figure,fullfile(out,'axisymmetric_panel.png'));
    report.guiCallbacksPassed=true;
end
disp(report);
save(fullfile(fileparts(mfilename('fullpath')),'output','axisymmetric_validation.mat'),'report');
end
