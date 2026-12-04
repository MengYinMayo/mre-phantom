function arrows=mre_cutaway_vectors(s,v,scale)
% In-plane projections on the horizontal cut and two radial cut faces.
% Coordinates are millimeters; scale maps displacement in meters to mm.
% A small normal offset avoids hiding arrows in their colored surface.
radius=s.config.radius; height=s.config.height; depth=v.depth;
container=axisym_is_container(s.config);
if container, first=depth; last=height; normal=1;
else, first=0; last=depth; normal=-1; end
r=linspace(.08*radius,.92*radius,7);
theta=linspace(-pi/2+.1,pi-.1,9);
[R,T]=meshgrid(r,theta);
ur=interp2(s.r,s.z,v.ur,R,depth*ones(size(R)),'linear');
offset=min(radius,height)*1000*.002;
arrows=cell(1,3);
arrows{1}={1000*R.*cos(T),1000*R.*sin(T), ...
    -1000*depth*ones(size(R))+normal*offset, ...
    scale*ur.*cos(T),scale*ur.*sin(T),zeros(size(R))};
z=linspace(first+.05*(last-first),last-.05*(last-first),9);
[R,Z]=meshgrid(r,z);
ur=interp2(s.r,s.z,v.ur,R,Z,'linear');
uz=interp2(s.r,s.z,v.uz,R,Z,'linear');
for k=1:2
    theta=-pi/2+(k-1)*3*pi/2;
    x=1000*R*cos(theta); y=1000*R*sin(theta);
    if k==1, x=x-offset; else, y=y-offset; end
    arrows{k+1}={x,y,-1000*Z,scale*ur*cos(theta),scale*ur*sin(theta),-scale*uz};
    if first==last, arrows{k+1}=repmat({NaN},1,6); end
end
end
