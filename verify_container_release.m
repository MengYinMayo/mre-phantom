function report=verify_container_release(smokeFolder)
% Recompute exported compiled-app cases in MATLAB and compare full fields.
% Run after MREPhantom.exe --smoke-test "absolute smokeFolder".
assert(contains(fileread(fullfile(smokeFolder,'PASS.txt')),'isdeployed=1'), ...
    'A successful compiled-process smoke test is required.');
files={'container_reference.mat','container_burst_reference.mat'};
variables={'container','containerBurst'};
report=struct;
for j=1:2
    loaded=load(fullfile(smokeFolder,files{j}),variables{j});
    actual=loaded.(variables{j}); reference=axisym_simulate(actual.config);
    for name={'ur','uz','relativez'}
        key=name{1}; delta=actual.(key)-reference.(key);
        errorValue=norm(delta(:))/max(norm(reference.(key)(:)),realmin);
        report.(variables{j}).(key)=errorValue;
        assert(errorValue<1e-8,'Compiled/source mismatch for %s %s.',variables{j},key);
    end
end
save(fullfile(smokeFolder,'source_comparison.mat'),'report');
fid=fopen(fullfile(smokeFolder,'SOURCE_COMPARISON.txt'),'w'); assert(fid>=0);
clean=onCleanup(@()fclose(fid)); %#ok<NASGU>
for j=1:2
    fprintf(fid,'%s relative L2 errors: ur %.4g; uz %.4g; relativez %.4g\n', ...
        variables{j},report.(variables{j}).ur,report.(variables{j}).uz,report.(variables{j}).relativez);
end
fprintf(fid,'Compared complete complex fields; tolerance 1e-8. Runtime-only installation test not performed here.\n');
disp(report);
end
