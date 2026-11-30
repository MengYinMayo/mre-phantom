function mre_deployment_smoke(folder)
% Exercise the compiled interface without interactive dialogs.
assert(isfolder(folder),'Create the smoke-test output folder first.');
app=mre_phantom_app('off'); cleanup=onCleanup(@()app.Close()); %#ok<NASGU>
s=app.GetSimulation();
assert(~isempty(s) && all(isfinite(s.slowz),'all'));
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
fid=fopen(fullfile(folder,'PASS.txt'),'w'); assert(fid>=0);
fprintf(fid,'Passed: GUI startup, calculation, timer playback, depth, Springpot, burst, PNG and MAT export.\n');
fprintf(fid,'isdeployed=%d\nMATLAB=%s\n',isdeployed,version); fclose(fid);
end
