function app=mre_phantom_app(visibility)
% MRE_PHANTOM_APP Interactive circular-driver, axisymmetric phantom explorer.
% Run: mre_phantom_app
% Returns handles/callbacks for repeatable GUI testing; no extra toolboxes.
if nargin<1, visibility='on'; end
c0=axisym_defaults; S=[]; busy=false; dirtyFlag=false; frameTime=0; phand=struct;
F=uifigure('Name','Axisymmetric MRE phantom | circular normal driver', ...
    'Position',[40 40 1480 940],'Visible',visibility,'Color',[.96 .97 .99]);
F.CloseRequestFcn=@closeApp;
root=uigridlayout(F,[1 2]); root.ColumnWidth={365,'1x'};
panel=uipanel(root,'Title','Experiment controls');
g=uigridlayout(panel,[23 2]); g.ColumnWidth={205,'1x'};
g.RowHeight=[{26} repmat({24},1,17) {34,160,105,42,26}];
g.Scrollable='on'; g.RowSpacing=3;
heading=uilabel(g,'Text','Homogeneous cylindrical phantom','FontWeight','bold');
heading.Layout.Row=1; heading.Layout.Column=[1 2];
ui.f0=number(2,'Central frequency (Hz)',c0.f0,[10 200]);
ui.Gp=number(3,'Storage / shear G'' (kPa)',c0.Gp/1000,[.1 100]);
ui.Gpp=number(4,'Loss modulus G'''' (kPa)',c0.Gpp/1000,[.001 100]);
ui.rho=number(5,'Density (kg/m^3)',c0.rho,[500 2000]);
ui.diameter=number(6,'Phantom diameter (mm)',2*c0.radius*1000,[20 600]);
ui.height=number(7,'Phantom height (mm)',c0.height*1000,[10 400]);
ui.source=number(8,'Circular driver diameter (mm)',2*c0.sourceRadius*1000,[5 300]);
ui.pressure=number(9,'Center pressure (Pa)',c0.pressure,[.001 10000]);
ui.model=choice(10,'Frequency dependence',{'Kelvin-Voigt','Springpot'});
ui.excitation=choice(11,'Excitation',{'Harmonic','Short multitone burst'});
ui.cycles=number(12,'Burst length (central cycles)',c0.burstCycles,[1 12]);
ui.view=choice(13,'Displacement field',{'Slow: surface + shear','Shear (SV)'}); ui.view.ValueChangedFcn=@displayChanged;
ui.topColor=choice(14,'Top-view color',{'Axial u_z','Radial u_r'}); ui.topColor.ValueChangedFcn=@displayChanged;
ui.depth=number(15,'Top-view depth (mm)',30,[0 c0.height*1000]); ui.depth.ValueChangedFcn=@displayChanged;
lab=uilabel(g,'Text','Phase / record position (%)'); lab.Layout.Row=16; lab.Layout.Column=1;
ui.time=uislider(g,'Limits',[0 100],'Value',0,'MajorTicks',[], ...
    'ValueChangedFcn',@timeChanged,'ValueChangingFcn',@timeDragging);
ui.time.Layout.Row=16; ui.time.Layout.Column=2;
ui.colorLimit=number(17,'Color limit (um; 0 = auto)',0,[0 100000]); ui.colorLimit.ValueChangedFcn=@displayChanged;
ui.arrowGain=number(18,'Arrow display gain',1,[.1 20]); ui.arrowGain.ValueChangedFcn=@displayChanged;
bg=uigridlayout(g,[1 3]); bg.Layout.Row=19; bg.Layout.Column=[1 2]; bg.Padding=0;
ui.update=uibutton(bg,'Text','Update fields','ButtonPushedFcn',@compute);
ui.play=uibutton(bg,'Text','Play','ButtonPushedFcn',@playPause);
ui.save=uibutton(bg,'Text','Save','ButtonPushedFcn',@saveResults);
ui.metrics=uitextarea(g,'Editable','off','FontName','Consolas','FontSize',12);
ui.metrics.Layout.Row=20; ui.metrics.Layout.Column=[1 2];
ui.boundary=uitextarea(g,'Editable','off','FontSize',12);
ui.boundary.Layout.Row=21; ui.boundary.Layout.Column=[1 2];
ui.status=uilabel(g,'Text','Initializing...','WordWrap','on');
ui.status.Layout.Row=22; ui.status.Layout.Column=[1 2];
ui.target=uibutton(g,'Text','Set G'''' for 1% shear return estimate','ButtonPushedFcn',@targetLoss);
ui.target.Layout.Row=23; ui.target.Layout.Column=[1 2];
right=uigridlayout(root,[4 2]); right.RowHeight={'1x',170,36,95}; right.ColumnWidth={'1x','1x'};
axSide=uiaxes(right); axSide.Layout.Row=1; axSide.Layout.Column=1;
axTop=uiaxes(right); axTop.Layout.Row=1; axTop.Layout.Column=2;
axDrive=uiaxes(right); axDrive.Layout.Row=2; axDrive.Layout.Column=1;
axAtt=uiaxes(right); axAtt.Layout.Row=2; axAtt.Layout.Column=2;
for ax=[axSide axTop axDrive axAtt]
    disableDefaultInteractivity(ax); ax.Toolbar.Visible='off';
end
capture=uigridlayout(right,[1 4]); capture.Layout.Row=3; capture.Layout.Column=[1 2];
capture.ColumnWidth={120,80,110,'1x'}; capture.Padding=0;
uilabel(capture,'Text','Recording rate (fps)');
ui.fps=uieditfield(capture,'numeric','Value',240,'Limits',[1 240],'ValueChangedFcn',@captureChanged);
uilabel(capture,'Text','Time sampling');
ui.sampling=uidropdown(capture,'Items',{'Camera samples','MRE phase steps'},'ValueChangedFcn',@captureChanged);
note=uilabel(right,'Text','','WordWrap','on','FontSize',12);
note.Layout.Row=4; note.Layout.Column=[1 2];
map=interp1([0 .5 1],[.15 .3 .8;1 1 1;.8 .15 .15],linspace(0,1,256));
tm=timer('ExecutionMode','fixedSpacing','Period',.08,'BusyMode','drop','TimerFcn',@tick);
app=struct('Figure',F,'Controls',ui,'SideAxes',axSide,'TopAxes',axTop, ...
    'Update',@compute,'Render',@render,'GetSimulation',@getSimulation,'Close',@closeApp);
compute();

    function value=getSimulation
        value=S;
    end
    function targetLoss(varargin)
        if busy, return; end
        try
            c=readControls(); c.Gpp=axisym_loss_for_return(c,.01);
            assert(c.Gpp/1000<=ui.Gpp.Limits(2),'Required loss modulus is outside the control range. Increase the phantom size.');
            ui.Gpp.Value=c.Gpp/1000; changed();
        catch ME
            ui.status.Text=ME.message;
        end
    end

    function e=number(row,label,value,limits)
        l=uilabel(g,'Text',label); l.Layout.Row=row; l.Layout.Column=1;
        e=uieditfield(g,'numeric','Value',value,'Limits',limits,'ValueChangedFcn',@changed);
        e.Layout.Row=row; e.Layout.Column=2;
    end
    function e=choice(row,label,items)
        l=uilabel(g,'Text',label); l.Layout.Row=row; l.Layout.Column=1;
        e=uidropdown(g,'Items',items,'ValueChangedFcn',@changed);
        e.Layout.Row=row; e.Layout.Column=2;
    end
    function c=readControls
        c=axisym_defaults; c.f0=ui.f0.Value; c.Gp=1000*ui.Gp.Value;
        c.Gpp=1000*ui.Gpp.Value; c.rho=ui.rho.Value;
        c.radius=ui.diameter.Value/2000; c.height=ui.height.Value/1000;
        c.sourceRadius=ui.source.Value/2000; c.pressure=ui.pressure.Value;
        c.model=ui.model.Value; c.excitation=ui.excitation.Value;
        c.burstCycles=ui.cycles.Value;
    end
    function changed(varargin)
        if busy, return; end
        stop(tm); ui.play.Text='Play'; dirtyFlag=true;
        updateMetrics(readControls());
        ui.status.Text='Parameters changed. Click Update fields; displayed maps still show the previous calculation.';
        ui.play.Enable='off'; ui.save.Enable='off';
    end
    function updateMetrics(c)
        p=axisym_properties(c);
        ui.metrics.Value={sprintf('At %.1f Hz:',c.f0), ...
            sprintf('Shear speed       %.3f m/s',p.speed), ...
            sprintf('Wavelength        %.1f mm',1000*p.wavelength), ...
            sprintf('Attenuation       %.3f Np/m',p.alpha), ...
            sprintf('                  %.3f dB/cm',p.alpha*20/log(10)/100), ...
            sprintf('1/e amplitude     %.1f mm',1000*p.decayLength), ...
            sprintf('Loss tangent      %.3f',p.lossTangent), ...
            sprintf('Damping ratio(eq) %.3f (%.1f%%)',p.dampingRatio,100*p.dampingRatio), ...
            sprintf('Loss angle        %.2f deg',p.lossAngle), ...
            sprintf('Equivalent eta    %.3f Pa s',p.viscosity)};
        if p.roundTrip<=.01, verdict='Material shear return estimate <1%.';
        else, verdict='Material alone may NOT suppress wall echoes.'; end
        ui.boundary.Value={'SIDE/BOTTOM: ideal matched exterior',verdict, ...
            sprintf('Shear round-trip factor: %.2f%%',100*p.roundTrip), ...
            sprintf('1%% target clearance: %.0f mm (current %.0f)',1000*p.requiredClearance,1000*p.clearance), ...
            'Plane-wave estimate, not a reflected-field solution; excludes P/Rayleigh returns.'};
    end
    function compute(varargin)
        if busy || ~isvalid(F), return; end
        stop(tm); ui.play.Text='Play'; busy=true;
        controls=controlsSafe('numeric'); set(controls,'Enable','off');
        drops=controlsSafe('dropdown'); set(drops,'Enable','off');
        ui.update.Enable='off'; ui.play.Enable='off'; ui.save.Enable='off';
        cleanup=onCleanup(@unlock); %#ok<NASGU>
        try
            c=readControls();
            assert(c.sourceRadius<c.radius,'Make the phantom wider than the driver.');
            ui.status.Text='Computing circular-source wave field...'; drawnow;
            c.progress=@progress; newS=axisym_simulate(c);
            S=newS; dirtyFlag=false; frameTime=0; ui.time.Value=0;
            ui.depth.Value=min(ui.depth.Value,c.height*1000); ui.depth.Limits=[0 c.height*1000];
            updateMetrics(c);
            plot(axDrive,S.driveTime*1000,c.pressure*S.drive,'LineWidth',1.2);
            xlabel(axDrive,'Time (ms)'); ylabel(axDrive,'Pressure (Pa)'); title(axDrive,'Center normal pressure'); grid(axDrive,'on');
            d=linspace(0,max(c.height,c.radius),200);
            plot(axAtt,d*1000,exp(-S.properties.alpha*d),'LineWidth',1.5);
            xlabel(axAtt,'Propagation distance (mm)'); ylabel(axAtt,'Amplitude / initial amplitude');
            title(axAtt,'Intrinsic plane shear decay at central frequency'); grid(axAtt,'on');
            render();
            ui.status.Text=sprintf('Ready | %d frequencies | %s. Depth and phase update immediately.',numel(S.frequency),c.excitation);
        catch ME
            dirtyFlag=true; ui.status.Text=['Calculation failed: ' ME.message];
            if strcmp(visibility,'on'), uialert(F,ME.message,'Cannot calculate'); else, rethrow(ME); end
        end
    end
    function unlock
        busy=false;
        if ~isvalid(F), return; end
        set(controlsSafe('numeric'),'Enable','on'); set(controlsSafe('dropdown'),'Enable','on');
        ui.update.Enable='on';
        if ~dirtyFlag && ~isempty(S), ui.play.Enable='on'; ui.save.Enable='on'; end
    end
    function a=controlsSafe(type)
        if strcmp(type,'numeric')
            a=[ui.f0 ui.Gp ui.Gpp ui.rho ui.diameter ui.height ui.source ui.pressure ui.cycles ui.depth ui.colorLimit ui.arrowGain];
        else
            a=[ui.model ui.excitation ui.view ui.topColor];
        end
    end
    function progress(j,n)
        if ~isvalid(F), error('Window closed.'); end
        ui.status.Text=sprintf('Computing frequency %d / %d...',j,n); drawnow;
    end
    function displayChanged(varargin)
        if ~busy && ~isempty(S), render(); end
    end
    function q=recording(t)
        q=axisym_recording(S,ui.fps.Value,ui.sampling.Value,t);
    end
    function captureChanged(varargin)
        if busy || isempty(S), return; end
        stop(tm); ui.play.Text='Play'; frameTime=0; ui.time.Value=0; render();
    end
    function timeChanged(varargin)
        if isempty(S) || busy, return; end
        q=recording(0); frameTime=ui.time.Value/100*q.duration; render();
    end
    function timeDragging(~,event)
        if isempty(S) || busy, return; end
        q=recording(0); frameTime=event.Value/100*q.duration; render();
    end
    function playPause(varargin)
        if busy || dirtyFlag || isempty(S), return; end
        if strcmp(tm.Running,'on'), stop(tm); ui.play.Text='Play';
        else, start(tm); ui.play.Text='Pause'; end
    end
    function tick(varargin)
        if ~isvalid(F) || busy || dirtyFlag, return; end
        q=recording(frameTime);
        if q.camera
            next=mod(q.index,numel(q.times))+1; frameTime=q.times(next);
        else
            if strcmp(S.config.excitation,'Harmonic'), step=S.duration/48; else, step=S.duration/160; end
            frameTime=mod(frameTime+step,S.duration);
        end
        ui.time.Value=100*frameTime/q.duration;
        render();
    end
    function render(varargin)
        if isempty(S) || ~isvalid(F), return; end
        q=recording(frameTime); frameTime=q.time;
        v=axisym_snapshot(S,frameTime,ui.depth.Value/1000,ui.view.Value);
        [ar,az]=axisym_components(S,ui.view.Value);
        if q.aliasRisk, verdict='CAMERA ALIASING RISK'; else, verdict='Below camera Nyquist limit'; end
        note.Text=sprintf(['Smooth zero-rim pressure source (not clamped displacement); radiating fast P motion hidden.\n' ...
            '%s: %.0f fps, Nyquist %.1f Hz; highest modeled %.1f Hz; %.2f frames / central cycle.\n' ...
            'Playback is slowed. Camera mode samples displacement only (no optical visibility/exposure model). Interior slices are simulation/MRE views.\n' ...
            'Side/bottom: matched exterior, no wall echoes. MRE phase steps are synchronized samples, not camera frames.'], ...
            verdict,q.fps,q.nyquist,q.maxFrequency,q.samplesPerCentralCycle);
        if q.aliasRisk, note.FontColor=[.7 .2 .05]; else, note.FontColor=[.15 .2 .25]; end
        weights=reshape(abs(S.coefficient),1,1,[]);
        maxVector=max(sum((abs(ar)+abs(az)).*weights,3),[],'all');
        lim=ui.colorLimit.Value; topLim=lim;
        radialBound=sum(abs(ar).*weights,3); axialBound=sum(abs(az).*weights,3);
        if lim==0
            lim=max(max(radialBound,[],'all')*1e6,.001);
            if strcmp(ui.topColor.Value,'Axial u_z'), bound=axialBound; else, bound=radialBound; end
            topLim=max(max(interp1(S.z,bound,v.depth))*1e6,.001);
        end
        arrow=ui.arrowGain.Value*min(S.config.radius,S.config.height)*1000/12/max(maxVector,eps);
        ix=1:max(1,round(numel(v.sideX)/27)):numel(v.sideX);
        iz=2:max(1,round(numel(S.z)/15)):numel(S.z);
        [X,Z]=meshgrid(v.sideX(ix)*1000,S.z(iz)*1000);
        if ~isfield(phand,'sideImage')
            phand.sideImage=imagesc(axSide,v.sideX*1000,S.z*1000,v.sideHorizontal*1e6);
            hold(axSide,'on');
            phand.sideQ=quiver(axSide,X,Z,v.sideHorizontal(iz,ix)*arrow,v.sideAxial(iz,ix)*arrow,0,'k');
            phand.source=plot(axSide,[-1 1]*S.config.sourceRadius*1000,[0 0],'k','LineWidth',5);
            phand.slice=yline(axSide,v.depth*1000,'--','Top slice','Color',[.1 .55 .2]);
            hold(axSide,'off'); colormap(axSide,map); colorbar(axSide);
        else
            set(phand.sideImage,'XData',v.sideX*1000,'YData',S.z*1000,'CData',v.sideHorizontal*1e6);
            set(phand.sideQ,'XData',X,'YData',Z,'UData',v.sideHorizontal(iz,ix)*arrow,'VData',v.sideAxial(iz,ix)*arrow);
            phand.source.XData=[-1 1]*S.config.sourceRadius*1000; phand.slice.Value=v.depth*1000;
        end
        axis(axSide,'equal'); xlim(axSide,[-1 1]*S.config.radius*1000); ylim(axSide,[0 S.config.height*1000]); axSide.YDir='reverse';
        xlabel(axSide,'Diameter coordinate x (mm)'); ylabel(axSide,'Depth z (mm)');
        title(axSide,{'Slow waves | central side view',sprintf('u_x (um), t = %.1f ms | %s',frameTime*1000,ui.sampling.Value)});
        clim(axSide,[-lim lim]);
        xy=linspace(-S.config.radius,S.config.radius,2*numel(S.r)-1); [XX,YY]=meshgrid(xy);
        RR=hypot(XX,YY); mask=RR<=S.config.radius;
        radial=interp1(S.r,v.topRadial,RR,'linear',NaN);
        axial=interp1(S.r,v.topAxial,RR,'linear',NaN);
        if strcmp(ui.topColor.Value,'Axial u_z'), C=axial; else, C=radial; end
        C(~mask)=NaN;
        ia=1:max(1,round(numel(xy)/16)):numel(xy);
        ux=radial.*XX./max(RR,eps); uy=radial.*YY./max(RR,eps);
        th=linspace(0,2*pi,181);
        if ~isfield(phand,'topImage')
            phand.topImage=imagesc(axTop,xy*1000,xy*1000,C*1e6); phand.topImage.AlphaData=double(mask);
            hold(axTop,'on');
            phand.topQ=quiver(axTop,XX(ia,ia)*1000,YY(ia,ia)*1000,ux(ia,ia)*arrow,uy(ia,ia)*arrow,0,'k');
            phand.wall=plot(axTop,S.config.radius*1000*cos(th),S.config.radius*1000*sin(th),'k');
            phand.disk=plot(axTop,S.config.sourceRadius*1000*cos(th),S.config.sourceRadius*1000*sin(th),'k--');
            hold(axTop,'off'); colormap(axTop,map); colorbar(axTop);
        else
            set(phand.topImage,'XData',xy*1000,'YData',xy*1000,'CData',C*1e6,'AlphaData',double(mask));
            set(phand.topQ,'XData',XX(ia,ia)*1000,'YData',YY(ia,ia)*1000,'UData',ux(ia,ia)*arrow,'VData',uy(ia,ia)*arrow);
            set(phand.wall,'XData',S.config.radius*1000*cos(th),'YData',S.config.radius*1000*sin(th));
            set(phand.disk,'XData',S.config.sourceRadius*1000*cos(th),'YData',S.config.sourceRadius*1000*sin(th));
        end
        axis(axTop,'equal'); xlim(axTop,[-1 1]*S.config.radius*1000); ylim(axTop,[-1 1]*S.config.radius*1000); axTop.YDir='normal';
        xlabel(axTop,'x (mm)'); ylabel(axTop,'y (mm)');
        title(axTop,{sprintf('Top view | depth %.1f mm',v.depth*1000),[ui.topColor.Value ' (um); arrows in x-y']});
        clim(axTop,[-topLim topLim]);
        drawnow limitrate;
    end
    function saveResults(varargin)
        if busy || dirtyFlag || isempty(S), return; end
        stop(tm); ui.play.Text='Play';
        if isdeployed
            base=uigetdir(pwd,'Choose a folder for simulation results');
            if isequal(base,0), return; end
        else
            base=fullfile(fileparts(mfilename('fullpath')),'output');
        end
        try
        folder=fullfile(base,['axisymmetric_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'))]);
        [ok,msg]=mkdir(folder); assert(ok,'Cannot create results folder: %s',msg);
        simulation=S; view=struct('time',frameTime,'depth_mm',ui.depth.Value, ...
            'component',ui.view.Value,'topColor',ui.topColor.Value,'colorLimit_um',ui.colorLimit.Value,'arrowGain',ui.arrowGain.Value, ...
            'recording',recording(frameTime),'samplingMode',ui.sampling.Value); %#ok<NASGU>
        save(fullfile(folder,'simulation.mat'),'simulation','view','-v7.3');
        exportapp(F,fullfile(folder,'control_panel.png'));
        ui.status.Text=['Saved data and panel: ' folder];
        catch ME
            ui.status.Text=['Save failed: ' ME.message];
            if strcmp(visibility,'on'), uialert(F,ME.message,'Cannot save results'); else, rethrow(ME); end
        end
    end
    function closeApp(varargin)
        if isvalid(tm), stop(tm); delete(tm); end
        if isvalid(F), delete(F); end
    end
end

