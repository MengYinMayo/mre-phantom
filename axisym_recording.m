function q=axisym_recording(s,fps,mode,requestedTime)
% Physical camera sample spacing is independent of GUI playback speed.
validateattributes(fps,{'numeric'},{'scalar','finite','>=',1,'<=',240});
q.camera=strcmp(mode,'Camera samples'); q.fps=fps;
q.duration=s.duration;
if q.camera && strcmp(s.config.excitation,'Harmonic')
    q.duration=max(.2,4/s.config.f0);
end
q.times=(0:floor(q.duration*fps))/fps;
if q.camera
    idx=min(max(round(requestedTime*fps)+1,1),numel(q.times));
    q.index=idx; q.time=q.times(idx);
else
    q.index=NaN; q.time=min(max(requestedTime,0),q.duration);
end
q.nyquist=fps/2; q.maxFrequency=max(s.frequency);
q.aliasRisk=q.maxFrequency>=q.nyquist;
q.samplesPerCentralCycle=fps/s.config.f0;
end
