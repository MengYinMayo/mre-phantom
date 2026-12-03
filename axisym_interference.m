function d=axisym_interference(s)
% Heuristic for spatially resolved, standing-like axial motion in either mode.
% NOT a reflected-energy estimate or an MRE stiffness inversion.
d=struct('assessed',false,'warning',false,'standingFraction',NaN, ...
    'phaseRigidity',[],'nodeCount',[],'frequency',s.frequency);
if axisym_is_container(s.config)
    field=s.relativez; scale=s.config.containerAmplitude;
    d.field='Container-relative axial displacement';
else
    field=s.slowz; scale=max(abs(field),[],'all');
    d.field='Top-disk slow axial displacement (surface + shear)';
end
ir=find(s.r>=.1*s.config.radius & s.r<=.9*s.config.radius);
iz=find(s.z>=.25*s.config.height & s.z<=.75*s.config.height);
if numel(ir)<8 || numel(iz)<3, return; end
weights=repmat(s.r(ir),numel(iz),1);
power=abs(s.coefficient).^2; energy=zeros(size(power)); flagged=false(size(power));
d.phaseRigidity=NaN(size(power)); d.nodeCount=zeros(size(power));
for j=find(power>=.1*max(power))
    p=axisym_properties(s.config,s.frequency(j));
    if s.r(ir(end))-s.r(ir(1))<p.wavelength, continue; end
    u=field(iz,ir,j);
    % Remove each slice's radial mean for assessment only, never for display.
    u=u-sum(weights.*u,2)./sum(weights,2);
    if max(abs(u),[],'all')<=1e-10*scale, continue; end
    e=sum(weights.*abs(u).^2,'all');
    q=sum(weights.*u.^2,'all');
    d.phaseRigidity(j)=min(1,abs(q)/e);
    % After a common phase rotation, require two resolved radial sign changes.
    % Discard near-zero samples so tiny numerical sign flips do not count.
    v=real(u*exp(-.5i*angle(q))); counts=zeros(size(v,1),1);
    for k=1:size(v,1)
        row=v(k,:); row=row(abs(row)>.1*max(abs(row)));
        counts(k)=sum(diff(sign(row))~=0);
    end
    d.nodeCount(j)=median(counts);
    energy(j)=power(j)*e;
    flagged(j)=d.phaseRigidity(j)>=.7 && d.nodeCount(j)>=2;
end
if sum(energy)>0
    d.assessed=true;
    d.standingFraction=sum(energy(flagged))/sum(energy);
    d.warning=d.standingFraction>=.5;
end
end
