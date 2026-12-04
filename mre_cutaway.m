function mre_cutaway(ax,s,v,component,limit,azimuth,elevation,map,arrowScale)
% Display an axisymmetric field on a cut cylinder, without changing physics.
% z is plotted as height relative to the physical top (negative below top).
if strcmp(component,'Axial u_z'), field=v.uz; else, field=v.ur; end
r=s.r(:)'; depth=v.depth; height=s.config.height; radius=s.config.radius;
container=axisym_is_container(s.config);
if container
    first=depth; last=height; hiddenEnd=0;
else
    first=0; last=depth; hiddenEnd=height;
end
z=unique([first; s.z(s.z>first & s.z<last); last]);
if numel(z)==1, z=[depth; depth]; end
theta=linspace(-pi/2,pi,121); % front quarter removed
[R,TH]=meshgrid(r,theta);
slice=interp1(s.z,field,depth,'linear');
surfaces=cell(1,5);
surfaces{1}={R.*cos(TH)*1000,R.*sin(TH)*1000,-depth*ones(size(R))*1000, ...
    repmat(slice,numel(theta),1)*1e6};
surfaces{5}={R.*cos(TH)*1000,R.*sin(TH)*1000,zeros(size(R)), ...
    repmat(field(1,:),numel(theta),1)*1e6};
[TH,Z]=meshgrid(theta,z);
wall=interp1(s.z,field(:,end),z,'linear');
surfaces{2}={radius*cos(TH)*1000,radius*sin(TH)*1000,-Z*1000, ...
    repmat(wall,1,numel(theta))*1e6};
[R,Z]=meshgrid(r,z); section=interp1(s.z,field,z,'linear');
for k=1:2
    angle=-pi/2+(k-1)*3*pi/2;
    surfaces{k+2}={R*cos(angle)*1000,R*sin(angle)*1000,-Z*1000,section*1e6};
end
% Reuse graphics during animation; data and cut geometry may both change.
h=ax.UserData;
if ~isstruct(h) || ~isfield(h,'surfaces') || ~all(isgraphics(h.surfaces))
    cla(ax); hold(ax,'on'); h=struct;
    h.surfaces=gobjects(1,5);
    for k=1:5
        data=surfaces{k};
        h.surfaces(k)=surf(ax,data{:},'EdgeColor','none','FaceColor','interp');
    end
    h.lines=gobjects(1,18);
    for k=1:18, h.lines(k)=plot3(ax,NaN,NaN,NaN,'k-','LineWidth',1); end
    h.arrows=gobjects(1,3);
    for k=1:3
        h.arrows(k)=quiver3(ax,NaN,NaN,NaN,NaN,NaN,NaN,0, ...
            'LineWidth',1,'MaxHeadSize',.7,'Clipping','off');
    end
    hold(ax,'off'); colormap(ax,map); h.colorbar=colorbar(ax);
    h.colorbar.Label.String='Displacement (um)'; ax.UserData=h;
else
    for k=1:5
        data=surfaces{k}; set(h.surfaces(k),'XData',data{1},'YData',data{2},'ZData',data{3},'CData',data{4});
    end
end
colormap(ax,map);
% Match the entire plot and its annotations to the zero-motion color.
if mean(map(round((size(map,1)+1)/2),:))<.5
    background=[0 0 0]; foreground=[1 1 1];
else
    background=[1 1 1]; foreground=[0 0 0];
end
ax.Color=background;
set(ax,'XColor',foreground,'YColor',foreground,'ZColor',foreground);
set(h.lines,'Color',foreground);
vectors=mre_cutaway_vectors(s,v,arrowScale);
for k=1:3
    data=vectors{k};
    set(h.arrows(k),'XData',data{1},'YData',data{2},'ZData',data{3}, ...
        'UData',data{4},'VData',data{5},'WData',data{6},'Color',foreground, ...
        'Visible',arrowScale>0);
end
h.colorbar.Color=foreground; h.colorbar.Label.Color=foreground;
h.surfaces(5).Visible=~container && depth>0;
lines=cell(1,18); count=0;
for zz=[first last]
    addLine(radius*cos(theta),radius*sin(theta),zz*ones(size(theta)),'-');
    for angle=[-pi/2 pi]
        addLine([0 radius*cos(angle)],[0 radius*sin(angle)],[zz zz],'-');
    end
end
for angle=[0 pi/2 pi 3*pi/2]
    addLine(radius*cos(angle)*[1 1],radius*sin(angle)*[1 1],[first last],'-');
end
addLine([0 0],[0 0],[first last],'-');
if hiddenEnd~=depth
    whole=linspace(0,2*pi,161);
    addLine(radius*cos(whole),radius*sin(whole),hiddenEnd*ones(size(whole)),':');
    for angle=[0 pi/2 pi 3*pi/2]
        addLine(radius*cos(angle)*[1 1],radius*sin(angle)*[1 1],[hiddenEnd depth],':');
    end
end
for k=1:numel(h.lines)
    if k<=count
        data=lines{k}; set(h.lines(k),'XData',data{1}*1000,'YData',data{2}*1000,'ZData',-data{3}*1000,'LineStyle',data{4});
    else
        set(h.lines(k),'XData',NaN,'YData',NaN,'ZData',NaN);
    end
end
axis(ax,'equal'); xlim(ax,[-radius radius]*1000); ylim(ax,[-radius radius]*1000);
zlim(ax,[-height 0]*1000); view(ax,azimuth,elevation); clim(ax,[-limit limit]);
xlabel(ax,'x (mm)'); ylabel(ax,'y (mm)'); zlabel(ax,'Depth (mm)');
set([ax.XLabel ax.YLabel ax.ZLabel ax.Title],'Color',foreground);
ax.ZTickLabel=compose('%g',abs(ax.ZTick)); ax.Box='off'; ax.XGrid='off'; ax.YGrid='off'; ax.ZGrid='off';
h.vectorScale=arrowScale; ax.UserData=h;
    function addLine(x,y,zvalue,style)
        count=count+1; lines{count}={x,y,zvalue,style};
    end
end
