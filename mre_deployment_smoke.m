function mre_deployment_smoke(folder)
% Exercise the compiled interface without interactive dialogs.
assert(isfolder(folder),'Create the smoke-test output folder first.');
app=mre_phantom_app('off'); cleanup=onCleanup(@()app.Close()); %#ok<NASGU>
s=app.GetSimulation();
assert(strcmp(s.config.sourceMode,'Vibrating rigid container') && strcmp(s.config.containerTop,'Bonded lid'));
assert(max(abs(s.relativez(1,:)),[],'all')==0);
assert(isfield(s,'interference') && strcmp(app.Controls.interference.Visible,'on'));
assert(~isfield(app.Controls,'target'));
assert(s.config.Gpp==300);
exportapp(app.Figure,fullfile(folder,'startup_panel.png'));
app.Controls.method.Value='Top pressure disk'; app.Controls.method.ValueChangedFcn([],[]); app.Update();
s=app.GetSimulation();
assert(~isempty(s) && all(isfinite(s.slowz),'all'));
assert(isfield(s,'interference') && strcmp(app.Controls.interference.Visible,'on'));
assert(contains(strjoin(app.Controls.interference.Value),'no wall echoes'));
reference=axisym_properties(axisym_defaults);
assert(abs(s.properties.speed-reference.speed)<1e-12);
app.Controls.play.ButtonPushedFcn([],[]); pause(.3);
app.Controls.play.ButtonPushedFcn([],[]);
app.Controls.depth.Value=45; app.Render();
app.Controls.model.Value='Springpot'; app.Update();
s=app.GetSimulation(); assert(strcmp(s.config.model,'Springpot'));
app.Controls.excitation.Value='Short multitone burst'; app.Update();
s=app.GetSimulation(); assert(numel(s.frequency)==80);
assert(all(isfinite(s.slowz),'all'));
exportapp(app.Figure,fullfile(folder,'compiled_panel.png'));
save(fullfile(folder,'compiled_simulation.mat'),'s','-v7.3');
check=load(fullfile(folder,'compiled_simulation.mat'),'s');
assert(isequal(check.s.slowz,s.slowz));
% Exercise the finite container in the ACTUAL compiled process as well.
app.Controls.method.Value='Vibrating rigid container';
app.Controls.method.ValueChangedFcn([],[]);
assert(strcmp(app.Controls.containerAmplitude.Enable,'on') && strcmp(app.Controls.pressure.Enable,'off'));
app.Controls.diameter.Value=80; app.Controls.height.Value=60;
app.Controls.source.Value=300; % irrelevant disk input must be ignored
app.Controls.excitation.Value='Harmonic'; app.Controls.model.Value='Kelvin-Voigt';
assert(strcmp(app.Controls.interference.Visible,'on'));
app.Update();
container=app.GetSimulation();
assert(isfield(container,'interference') && container.config.Gpp==300);
assert(strcmp(container.config.sourceMode,'Vibrating rigid container'));
assert(max(abs(container.relativez(:,end)),[],'all')==0);
assert(max(container.relativeResidual)<1e-6);
app.Controls.time.Value=20; app.Controls.time.ValueChangedFcn([],[]);
app.Render(); exportapp(app.Figure,fullfile(folder,'container_panel.png'));
app.Export(folder); assert(contains(app.Controls.status.Text,'Saved data and panel'));
save(fullfile(folder,'container_reference.mat'),'container','-v7.3');
app.Controls.view.Value='Container: laboratory'; app.Render();
app.Controls.view.Value='Container: relative'; app.Render();
app.Controls.play.ButtonPushedFcn([],[]); pause(.3); app.Controls.play.ButtonPushedFcn([],[]);
app.Controls.model.Value='Springpot'; app.Controls.excitation.Value='Short multitone burst';
app.Update(); containerBurst=app.GetSimulation();
assert(numel(containerBurst.frequency)==80 && all(isfinite(containerBurst.uz),'all'));
save(fullfile(folder,'container_burst_reference.mat'),'containerBurst','-v7.3');
app.Controls.method.Value='Top pressure disk'; app.Controls.method.ValueChangedFcn([],[]);
assert(strcmp(app.Controls.pressure.Enable,'on') && strcmp(app.Controls.containerAmplitude.Enable,'off'));
app.Controls.source.Value=30; app.Controls.excitation.Value='Harmonic'; app.Update();
assert(isfield(app.GetSimulation(),'slowz'));
fid=fopen(fullfile(folder,'PASS.txt'),'w'); assert(fid>=0);
fprintf(fid,'Passed: both vibration methods/materials, harmonic/burst, playback, depth/frame switching, bonded boundaries, automatic standing-pattern assessment without material changes, PNG/MAT export, and original solver.\n');
fprintf(fid,'isdeployed=%d\nMATLAB=%s\n',isdeployed,version); fclose(fid);
end
