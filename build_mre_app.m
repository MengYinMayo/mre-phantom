function releaseDir=build_mre_app(appVersion,runtimeDelivery)
% Build a versioned Windows executable and installer after validation.
% build_mre_app('0.3.6','web') downloads free Runtime during installation.
% build_mre_app('0.3.6','installer') bundles Runtime for offline installation.
if nargin<1, appVersion='0.3.6'; end
if nargin<2, runtimeDelivery='web'; end
assert(ispc,'Build Windows releases on Windows.');
assert(~isempty(regexp(appVersion,'^\d+\.\d+\.\d+$','once')), ...
    'Use a three-part numeric version, e.g. 0.1.0.');
runtimeDelivery=validatestring(runtimeDelivery,{'web','installer'});
root=fileparts(mfilename('fullpath'));
old=pwd; cleanup=onCleanup(@()cd(old)); cd(root); %#ok<NASGU>
originalPath=path; pathCleanup=onCleanup(@()path(originalPath)); %#ok<NASGU>
restoredefaultpath; addpath(root);
% Remove user startup locations from this build session only.
while ~isempty(which('startup'))
    startupFolder=fileparts(which('startup'));
    assert(~strcmp(startupFolder,root),'Do not place startup.m in the app source folder.');
    rmpath(startupFolder);
end
releaseDir=fullfile(root,'releases',[appVersion '_' char(datetime('now','Format','yyyyMMdd_HHmmss'))]);
mkdir(releaseDir);
diary(fullfile(releaseDir,'build.log')); diaryCleanup=onCleanup(@()diary('off')); %#ok<NASGU>
fprintf('MATLAB: %s\nApp version: %s\n',version,appVersion);
if ~isfolder(fullfile(root,'output')), mkdir(fullfile(root,'output')); end
report=validate_axisym(true);
validate_interference;
containerReport=validate_container(true);
save(fullfile(releaseDir,'validation.mat'),'report','containerReport');
results=compiler.build.standaloneWindowsApplication(fullfile(root,'mre_phantom_desktop.m'), ...
    'ExecutableName','MREPhantom','ExecutableVersion',appVersion, ...
    'OutputDir',fullfile(releaseDir,'application'),'AutoDetectDataFiles','off', ...
    'Verbose','on');
save(fullfile(releaseDir,'build_results.mat'),'results');
guide=fullfile(root,'INSTALL_AND_USE.txt');
compiler.package.installer(results,'ApplicationName','MRE Phantom', ...
    'Version',appVersion,'InstallerName',['MREPhantom_' strrep(appVersion,'.','_') '_Setup'], ...
    'OutputDir',fullfile(releaseDir,'installer'),'RuntimeDelivery',runtimeDelivery, ...
    'AdditionalFiles',{guide,fullfile(root,'INTERACTIVE_PHANTOM.txt'),fullfile(root,'README.md')}, ...
    'Summary','Axisymmetric viscoelastic phantom simulation', ...
    'InstallationNotes','MATLAB is not required. Free MATLAB Runtime is required; see INSTALL_AND_USE.txt.', ...
    'Verbose','on');
copyfile(guide,releaseDir);
copyfile(fullfile(root,'README.md'),releaseDir);
fid=fopen(fullfile(releaseDir,'BUILD_INFO.txt'),'w');
assert(fid>=0,'Cannot write build information.');
fprintf(fid,'MRE Phantom %s\nBuilt: %s\nMATLAB: %s\nPlatform: %s\nRuntime delivery: %s\n', ...
    appVersion,char(datetime('now')),version,computer,runtimeDelivery);
fprintf(fid,'Source validation passed. Runtime-only machine acceptance testing is a separate release step.\n');
fclose(fid);
fprintf('Release created: %s\n',releaseDir);
end
