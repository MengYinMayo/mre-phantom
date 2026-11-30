function report=validate_mre
% Numerical/physical checks independent of plotting.
c=mre_defaults; h=mre_field(60,c,.1);
assert(h.tractionResidual<1e-10,'Traction boundary condition failed');
assert(h.shearDivergenceResidual<1e-10,'SV divergence failed');
G=mre_modulus(60,c,.1); k=h.k;
assert(abs(c.rho*(2*pi*60/k)^2-G)/abs(G)<1e-12);
assert(imag(k)>0,'Passive wave must decay with distance');
% Known low-loss approximation alpha ~= w/cs * lossRatio/2.
kl=2*pi*60*sqrt(c.rho/mre_modulus(60,c,1e-4));
assert(abs(imag(kl)/(2*pi*60/sqrt(c.Gref/c.rho)*1e-4/2)-1)<1e-6);
c2=c; c2.Nx=2*c.Nx; h2=mre_field(60,c2,.1);
roi=h.z>=.01;
paddingError=norm(h.sx(roi,:)-h2.sx(roi,:),'fro')/norm(h2.sx(roi,:),'fro');
c3=c; c3.dx=c.dx/2; c3.Nx=c.Nx*2; h3=mre_field(60,c3,.1);
fine=interp1(h3.x,h3.sx.',h.x).';
gridError=norm(h.sx(roi,:)-fine(roi,:),'fro')/norm(fine(roi,:),'fro');
assert(paddingError<.02,'Increase Nx: periodic-image error exceeds 2%%');
assert(gridError<.02,'Refine dx: grid error exceeds 2%%');
report=struct('tractionResidual',h.tractionResidual,'SVdivergenceResidual',h.shearDivergenceResidual, ...
    'paddingRelativeError60Hz',paddingError,'gridRelativeError60Hz',gridError);
disp(report);
if ~exist(c.outputDir,'dir'), mkdir(c.outputDir); end
save(fullfile(c.outputDir,'validation.mat'),'report');
% Intrinsic parameter sweep: Gref means G', not |G*| or rho*c_phase^2.
rows=[];
for mu=[1 2 3 5 10 20]*1000
    for ratio=[.05 .1 .2 .3 .5]
        for freq=[30 60 90 120]
            cc=c; cc.Gref=mu; gg=mre_modulus(freq,cc,ratio);
            kk=2*pi*freq*sqrt(cc.rho/gg);
            rows(end+1,:)=[mu/1000 ratio freq real(gg)/1000 -imag(gg)/1000 ...
                2*pi*freq/real(kk) imag(kk) 1000/imag(kk) exp(-imag(kk)*.05)]; %#ok<AGROW>
        end
    end
end
T=array2table(rows,'VariableNames',{'Gref_kPa','lossRatio_ref','f_Hz','Gp_kPa','Gpp_kPa', ...
    'phaseSpeed_m_s','alpha_Np_m','decayLength_mm','amplitudeRatio_50mm'});
writetable(T,fullfile(c.outputDir,'intrinsic_parameter_sweep.csv'));
end
