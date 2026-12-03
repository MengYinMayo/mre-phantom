function validate_interference
% Independent traveling/standing analytic phasors, not solver self-comparison.
c=axisym_defaults; c.radius=.2; c.height=.1;
s.config=c; s.r=linspace(0,c.radius,401); s.z=linspace(0,c.height,21)';
s.frequency=c.f0; s.coefficient=1;
p=axisym_properties(c); k=real(p.k);
s.relativez=repmat(c.containerAmplitude*cos(k*s.r),numel(s.z),1);
d=axisym_interference(s); assert(d.assessed && d.warning);
s.relativez=s.relativez*exp(.73i); d=axisym_interference(s); assert(d.warning);
s.relativez=repmat(c.containerAmplitude*exp(1i*k*s.r),numel(s.z),1);
d=axisym_interference(s); assert(d.assessed && ~d.warning);
s.relativez=repmat(c.containerAmplitude*(exp(1i*k*s.r)+.6*exp(-1i*k*s.r)),numel(s.z),1);
d=axisym_interference(s); assert(d.warning);
s.relativez(:)=c.containerAmplitude; d=axisym_interference(s); assert(~d.warning);
s.relativez(:)=0; d=axisym_interference(s); assert(~d.assessed && ~d.warning);
s.relativez=repmat(c.containerAmplitude*cos(k*s.r),numel(s.z),1);
s.relativez(:,:,2)=repmat(c.containerAmplitude*exp(1i*k*s.r),numel(s.z),1);
s.frequency=[c.f0 c.f0]; s.coefficient=[1 .1];
d=axisym_interference(s); assert(d.warning);
s.coefficient=[.1 1]; d=axisym_interference(s); assert(~d.warning);
s.config.sourceMode='Top pressure disk'; s.slowz=s.relativez;
s.coefficient=[1 .1]; d=axisym_interference(s); assert(d.warning);
s.coefficient=[.1 1]; d=axisym_interference(s); assert(~d.warning);
s.slowz(:)=0; d=axisym_interference(s); assert(~d.assessed && ~d.warning);
disp('Interference heuristic: analytic standing/traveling/mixed, phase, zero and spectrum checks passed.');
end
