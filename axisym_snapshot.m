function v=axisym_snapshot(s,t,depth,component)
% Depth is interpolated rather than rounded to a slice.
if nargin<4, component='Slow: surface + shear'; end
ph=reshape(s.coefficient.*exp(-2i*pi*s.frequency*t),1,1,[]);
[ur,uz]=axisym_components(s,component);
v.ur=real(sum(ur.*ph,3)); v.uz=real(sum(uz.*ph,3));
v.depth=min(max(depth,0),s.z(end));
v.topRadial=interp1(s.z,v.ur,v.depth,'linear');
v.topAxial=interp1(s.z,v.uz,v.depth,'linear');
v.sideX=[-fliplr(s.r(2:end)) s.r];
v.sideHorizontal=[-fliplr(v.ur(:,2:end)) v.ur];
v.sideAxial=[fliplr(v.uz(:,2:end)) v.uz];
end
