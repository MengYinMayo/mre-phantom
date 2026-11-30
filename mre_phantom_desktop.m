function mre_phantom_desktop(varargin)
% Standalone entry point. Keep the UI alive until its window closes.
if nargin>=1 && strcmp(varargin{1},'--smoke-test')
    assert(nargin==2,'Supply an output folder for the smoke test.');
    mre_deployment_smoke(varargin{2});
    return;
end
try
    app=mre_phantom_app;
    waitfor(app.Figure);
catch ME
    logFile=fullfile(tempdir,'MREPhantom_startup_error.txt');
    fid=fopen(logFile,'w');
    if fid>=0
        fprintf(fid,'%s',getReport(ME,'extended','hyperlinks','off')); fclose(fid);
    end
    errordlg(sprintf('The app could not start.\n%s\n\nDiagnostic log: %s', ...
        ME.message,logFile),'MRE Phantom startup error','modal');
    rethrow(ME);
end
end
