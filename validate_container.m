function report=validate_container(testGUI)
% Independent mechanics checks for the finite vibrating-container formulation.
if nargin<1, testGUI=false; end
c=axisym_defaults; c.sourceMode='Vibrating rigid container';
c.containerTop='Free surface'; % Preserve the established free-top benchmark.
c.radius=.04; c.height=.06; c.nr=31; c.nz=41; c.Gpp=600;
mesh=container_mesh(c); t=mesh.translation;
volume=pi*c.radius^2*c.height;
assert(abs(t'*mesh.M*t/volume-1)<1e-12,'Consistent mass integrates the cylinder volume.');
assert(norm(mesh.Kd*t)<1e-12*norm(mesh.Kd,'fro'));
assert(norm(mesh.Kv*t)<1e-12*norm(mesh.Kv,'fro'));
% Uniform volumetric expansion: epsilon_rr=epsilon_zz=epsilon_tt=1.
[rr,zz]=meshgrid(mesh.r,mesh.z); a=zeros(size(t));
a(1:2:end)=rr(:); a(2:2:end)=zz(:);
assert(abs(a'*mesh.Kv*a/(9*volume)-1)<1e-12);
assert(abs(a'*mesh.Kd*a)<1e-12*volume);
% Axisymmetric pure shear uz=r^2 has strain gamma_rz=2r.
% Q1 piecewise interpolation converges to integrated shear energy 2*pi*H*R^4.
a(:)=0; a(2:2:end)=rr(:).^2;
energy=a'*mesh.Kd*a;
assert(abs(energy/(2*pi*c.height*c.radius^4)-1)<.002);
% Independent exact anti-plane cylindrical shear benchmark. Prescribe its
% Bessel profile on both end planes (TEST ONLY, not the physical container).
cb=c; cb.nr=81; cb.nz=9; mb=container_mesh(cb);
pb=axisym_properties(cb); [rb,~]=meshgrid(mb.r,mb.z);
exact=cb.containerAmplitude*besselj(0,pb.k*rb)/besselj(0,pb.k*cb.radius);
ub=complex(zeros(size(mb.translation))); ub(2:2:end)=exact(:);
nb=cb.nr*cb.nz; ends=unique([1:cb.nz:nb cb.nz:cb.nz:nb]);
fixed=unique([mb.fixed 2*ends-1 2*ends]); free=setdiff(1:2*nb,fixed);
Db=pb.G*mb.Kd+cb.bulk*mb.Kv-cb.rho*(2*pi*cb.f0)^2*mb.M;
ub(free)=-Db(free,free)\(Db(free,fixed)*ub(fixed));
besselErr=norm(ub(2:2:end)-exact(:))/norm(exact(:));
assert(besselErr<.01,'Analytical Bessel shear benchmark exceeds 1%%.');
h=container_field(c,c.f0,mesh);
assert(h.relativeResidual<1e-6 && h.dissipatedPower>0);
assert(max(abs(h.ur(:,1)))==0);
assert(max(abs(h.uz(:,end)-c.containerAmplitude))==0);
assert(max(abs(h.uz(end,:)-c.containerAmplitude))==0);
assert(max(abs(h.ur(:,end)))==0 && max(abs(h.ur(end,:)))==0);
% Linear forcing, and invariance to pressure/source diameter in this mode.
cc=c; cc.containerAmplitude=2*c.containerAmplitude; cc.pressure=123; cc.sourceRadius=2*c.radius;
hh=container_field(cc,c.f0,mesh);
assert(norm(hh.relativez-2*h.relativez,'fro')<1e-11*norm(h.relativez,'fro'));
% Quasistatic limit approaches rigid translation; moving-frame response ~f^2.
lo=container_field(c,.1,mesh); lo2=container_field(c,.2,mesh);
ratio=norm(lo2.relativez,'fro')/norm(lo.relativez,'fro');
assert(abs(ratio/4-1)<.01);
% Refinement comparison measures the small relative field, not rigid translation.
cf=c; cf.nr=2*c.nr-1; cf.nz=2*c.nz-1;
hf=container_field(cf,c.f0);
fine=hf.relativez(1:2:end,1:2:end);
err=norm(h.relativez-fine,'fro')/norm(fine,'fro');
assert(err<.08,'Finite container relative-field refinement error exceeds 8%%.');
% Passive springpot, bonded-lid boundary, and finite simulation integration.
cc=c; cc.model='Springpot'; cc.containerTop='Bonded lid';
hc=container_field(cc,c.f0);
assert(max(abs(hc.uz(1,:)-cc.containerAmplitude))==0 && hc.dissipatedPower>=0);
s=axisym_simulate(c); [ur,uz]=axisym_components(s,'Container: relative');
legacy=c; legacy.sourceMode='Moving rigid container'; legacy=axisym_simulate(legacy);
assert(isequal(s.uz,legacy.uz) && strcmp(legacy.config.sourceMode,'Vibrating rigid container'));
% The damping helper targets only a specified plane-wave travel distance.
% It must ignore the inactive disk radius, retain G', and handle impossibility.
damped=c; damped.sourceRadius=2*c.radius;
damped.Gpp=axisym_loss_for_return(damped,.01); pd=axisym_properties(damped);
assert(abs(exp(-2*pd.alpha*c.radius)-.01)<1e-10 && damped.Gp==c.Gp);
assert(axisym_loss_for_return(damped,.02)==damped.Gpp);
tiny=c; tiny.radius=.001; failed=false;
try, axisym_loss_for_return(tiny,.01); catch, failed=true; end
assert(failed,'An unattainable attenuation target must fail rather than promise suppression.');
assert(isequal(ur,s.ur) && isequal(uz,s.relativez));
assert(norm(s.uz-s.relativez-c.containerAmplitude,'fro')<1e-14);
assert(isnan(s.properties.roundTrip));
% Check the actual default, wavelength-adapted mesh as well as the small case.
cd=axisym_defaults; cd.sourceMode='Vibrating rigid container';
cd.containerTop='Free surface'; % Original geometry/refinement regression.
sd=axisym_simulate(cd); refined=sd.config;
refined.nr=2*refined.nr-1; refined.nz=2*refined.nz-1;
hd=container_field(refined,refined.f0);
defaultErr=norm(sd.relativez-hd.relativez(1:2:end,1:2:end),'fro')/norm(hd.relativez(1:2:end,1:2:end),'fro');
assert(defaultErr<.08,'Default container mesh needs further refinement.');
report=struct('besselBenchmarkError',besselErr,'relativeResidual',h.relativeResidual,'relativeFieldRefinementError',err, ...
    'defaultRelativeFieldRefinementError',defaultErr, ...
    'quasistaticFrequencyScaling',ratio,'dissipatedPower_W',h.dissipatedPower, ...
    'peakRelativeToContainer',max(abs(h.relativez),[],'all')/c.containerAmplitude);
if testGUI
    app=mre_phantom_app('off'); clean=onCleanup(@()app.Close()); %#ok<NASGU>
    startup=app.GetSimulation();
    assert(strcmp(startup.config.sourceMode,'Vibrating rigid container') && strcmp(startup.config.containerTop,'Bonded lid'));
    assert(strcmp(app.Controls.view.Value,'Container: relative'));
    assert(max(abs(startup.relativez(1,:)),[],'all')==0);
    app.Controls.containerTop.Value='Free surface';
    app.Controls.method.Value='Vibrating rigid container';
    app.Controls.method.ValueChangedFcn([],[]);
    assert(strcmp(app.Controls.containerAmplitude.Enable,'on') && strcmp(app.Controls.pressure.Enable,'off'));
    app.Controls.diameter.Value=80; app.Controls.height.Value=60;
    app.Controls.source.Value=300; % irrelevant top-disk diameter must not block
    originalGp=app.Controls.Gp.Value;
    assert(~isfield(app.Controls,'target') && strcmp(app.Controls.interference.Visible,'on'));
    originalLoss=app.Controls.Gpp.Value;
    app.Update(); s=app.GetSimulation();
    assert(app.Controls.Gp.Value==originalGp && app.Controls.Gpp.Value==originalLoss);
    assert(isfield(s,'interference'));
    app.Controls.Gpp.ValueChangedFcn([],[]);
    assert(contains(strjoin(app.Controls.interference.Value),'pending'));
    app.Update();
    assert(strcmp(s.config.sourceMode,'Vibrating rigid container'));
    assert(strcmp(app.Controls.view.Value,'Container: relative'));
    app.Controls.view.Value='Container: laboratory'; app.Render();
    app.Controls.view.Value='Container: relative'; app.Render();
    app.Controls.play.ButtonPushedFcn([],[]); pause(.3); app.Controls.play.ButtonPushedFcn([],[]);
    app.Controls.containerTop.Value='Bonded lid'; app.Update();
    s=app.GetSimulation(); assert(max(abs(s.relativez(1,:)),[],'all')==0);
    app.Controls.containerTop.Value='Free surface';
    app.Controls.excitation.Value='Short multitone burst'; app.Update();
    s=app.GetSimulation(); assert(numel(s.frequency)==80 && all(isfinite(s.uz),'all'));
    app.Controls.method.Value='Top pressure disk'; app.Controls.method.ValueChangedFcn([],[]);
    app.Controls.Gpp.Value=.3;
    assert(strcmp(app.Controls.pressure.Enable,'on') && strcmp(app.Controls.containerAmplitude.Enable,'off'));
    app.Controls.source.Value=30; app.Controls.excitation.Value='Harmonic'; app.Update();
    s=app.GetSimulation(); assert(isfield(s,'slowz'));
    report.guiCallbacksPassed=true;
end
disp(report);
end
