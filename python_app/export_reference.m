function export_reference
% Generate independent MATLAB 0.2.4 references for the Python port.
here=fileparts(mfilename('fullpath')); addpath(fileparts(here));
out=fullfile(here,'validation','reference'); if ~isfolder(out), mkdir(out); end
cases={}; names={};
c=axisym_defaults;
cases{end+1}=c; names{end+1}='container_default';
for mode={'Vibrating rigid container','Top pressure disk'}
    for material={'Kelvin-Voigt','Springpot'}
        for excitation={'Harmonic','Short multitone burst'}
            c=axisym_defaults; c.radius=.04; c.height=.06; c.sourceRadius=.012;
            c.nr=25; c.nz=23; c.Gpp=600;
            c.sourceMode=mode{1}; c.model=material{1}; c.excitation=excitation{1};
            if strcmp(c.model,'Kelvin-Voigt'), c.containerTop='Free surface'; end
            cases{end+1}=c;
            names{end+1}=sprintf('case_%02d',numel(cases));
        end
    end
end
for j=1:numel(cases)
    fprintf('Reference %d/%d: %s\n',j,numel(cases),names{j});
    s=axisym_simulate(cases{j}); s.interference=axisym_interference(s);
    if strcmp(s.config.sourceMode,'Vibrating rigid container'), component='Container: relative';
    else, component='Slow: surface + shear'; end
    requested=.371*s.duration; depth=.413*s.config.height;
    v=axisym_snapshot(s,requested,depth,component);
    q=axisym_recording(s,137,'Camera samples',requested);
    config=s.config; config=rmfield(config,'progress');
    config_json=jsonencode(config);
    save(fullfile(out,[names{j} '.mat']),'s','v','q','config_json','requested','depth','component','-v7');
end
fid=fopen(fullfile(out,'REFERENCE_INFO.txt'),'w');
fprintf(fid,'MATLAB %s\nReference source: MRE Phantom 0.2.4\nCases: %d\n',version,numel(cases)); fclose(fid);
end
