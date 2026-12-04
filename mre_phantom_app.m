function app=mre_phantom_app(visibility)
% MRE_PHANTOM_APP Interactive circular-driver, axisymmetric phantom explorer.
% Run: mre_phantom_app
% Returns handles/callbacks for repeatable GUI testing; no extra toolboxes.
if nargin<1, visibility='on'; end
c0=axisym_defaults; S=[]; T=[]; busy=false; dirtyFlag=false; frameTime=0;
F=uifigure('Name','MRE Phantom 0.3.6 | two-material comparison', ...
    'Position',[40 40 1480 940],'Visible',visibility,'Color',[.96 .97 .99]);
F.CloseRequestFcn=@closeApp;
root=uigridlayout(F,[1 2]); root.ColumnWidth={385,'1x'};
panel=uipanel(root,'Title','Experiment controls');
g=uigridlayout(panel,[27 2]); g.ColumnWidth={165,'1x'};
g.RowHeight=[{26} repmat({24},1,21) {34,0,110,65,0}];
g.RowHeight([4 5])={24,24};
g.Scrollable='on'; g.RowSpacing=2;
heading=uilabel(g,'Text','Homogeneous cylindrical phantom','FontWeight','bold');
heading.Layout.Row=1; heading.Layout.Column=[1 2];
ui.method=choice(2,'Vibration method',{'Top pressure disk','Vibrating rigid container'}); ui.method.ValueChangedFcn=@methodChanged;
ui.f0=number(3,'Central frequency (Hz)',c0.f0,[10 200]);
ui.palette=choice(4,'Zero-motion color',{'Black (awave)','White (blue-white-red)'}); ui.palette.ValueChangedFcn=@displayChanged;
ui.arrowGain=number(5,'Vector gain (0 = hide)',1,[0 20]); ui.arrowGain.ValueChangedFcn=@displayChanged;
ui.arrowGain.Tooltip='Shared magnification. Cut plane: radial in-plane motion; vertical faces: radial and axial motion.';

ui.rho=number(6,'Density (kg/m^3)',c0.rho,[500 2000]);
ui.diameter=number(7,'Phantom diameter (mm)',2*c0.radius*1000,[20 600]);
ui.height=number(8,'Phantom height (mm)',c0.height*1000,[10 400]);
ui.source=number(9,'Circular driver diameter (mm)',2*c0.sourceRadius*1000,[5 300]);
ui.pressure=number(10,'Center pressure (Pa)',c0.pressure,[.001 10000]);
ui.containerAmplitude=number(11,'Container peak motion (um)',1e6*c0.containerAmplitude,[.001 1000]);
ui.containerTop=choice(12,'Container top boundary',{'Free surface','Bonded lid'});
ui.model=choice(13,'Frequency dependence',{'Kelvin-Voigt','Springpot'});
ui.excitation=choice(14,'Excitation',{'Harmonic','Short multitone burst'});
ui.cycles=number(15,'Burst length (central cycles)',c0.burstCycles,[1 12]);
ui.view=choice(16,'Displacement field / frame',{'Slow: surface + shear','Shear (SV)'}); ui.view.ValueChangedFcn=@displayChanged;
ui.topColor=choice(17,'Wavefield color',{'Axial u_z','Radial u_r'}); ui.topColor.ValueChangedFcn=@displayChanged;
ui.azimuth=number(18,'View azimuth (deg)',-45,[-180 180]); ui.azimuth.ValueChangedFcn=@displayChanged;
ui.depth=number(19,'Cut depth from top (mm)',c0.height*1000/2,[0 c0.height*1000]); ui.depth.ValueChangedFcn=@displayChanged;
lab=uilabel(g,'Text','Phase / record position (%)'); lab.Layout.Row=20; lab.Layout.Column=1;
ui.time=uislider(g,'Limits',[0 100],'Value',0,'MajorTicks',[], ...
    'ValueChangedFcn',@timeChanged,'ValueChangingFcn',@timeDragging);
ui.time.Layout.Row=20; ui.time.Layout.Column=2;
ui.colorLimit=number(21,'Color limit (um; 0 = auto)',0,[0 100000]); ui.colorLimit.ValueChangedFcn=@displayChanged;
ui.elevation=number(22,'View elevation (deg)',25,[-85 85]); ui.elevation.ValueChangedFcn=@displayChanged;
bg=uigridlayout(g,[1 3]); bg.Layout.Row=23; bg.Layout.Column=[1 2]; bg.Padding=0;
ui.update=uibutton(bg,'Text','Update fields','ButtonPushedFcn',@compute);
ui.play=uibutton(bg,'Text','Play','ButtonPushedFcn',@playPause);
ui.save=uibutton(bg,'Text','Save','ButtonPushedFcn',@saveResults);
ui.boundary=uitextarea(g,'Editable','off','FontSize',11);
ui.boundary.Layout.Row=25; ui.boundary.Layout.Column=[1 2];
ui.status=uilabel(g,'Text','Initializing...','WordWrap','on');
ui.status.Layout.Row=26; ui.status.Layout.Column=[1 2];
right=uigridlayout(root,[4 2]); right.RowHeight={'1x',125,36,105}; right.ColumnWidth={'1x','1x'};
materialPanels=cell(1,2); axesCompare=gobjects(1,2);
for k=1:2
    panelK=uipanel(right,'Title',sprintf('Phantom %c','A'+k-1),'FontWeight','bold');
    panelK.Layout.Row=1; panelK.Layout.Column=k;
    mg=uigridlayout(panelK,[5 4]); mg.ColumnWidth={'1x',80,'1x',80};
    mg.RowHeight={30,'1x',75,80,24}; mg.Padding=[5 5 5 5];
    uilabel(mg,'Text','Storage G'' (kPa)');
    gp=uieditfield(mg,'numeric','Value',c0.Gp/1000,'Limits',[.1 100],'ValueChangedFcn',@changed);
    uilabel(mg,'Text','Loss G'''' (kPa)');
    gpp=uieditfield(mg,'numeric','Value',c0.Gpp/1000,'Limits',[.001 100],'ValueChangedFcn',@changed);
    if k==2, gp.Value=5; gpp.Value=1; end
    plotPanel=uipanel(mg,'BorderType','none'); plotPanel.Layout.Row=2; plotPanel.Layout.Column=[1 4];
    plotGrid=uigridlayout(plotPanel,[1 1]); plotGrid.Padding=0;
    ax=uiaxes(plotGrid); axesCompare(k)=ax;
    metrics=uitextarea(mg,'Editable','off','FontSize',11); metrics.Layout.Row=3; metrics.Layout.Column=[1 4];
    warningBox=uitextarea(mg,'Editable','off','FontSize',11); warningBox.Layout.Row=4; warningBox.Layout.Column=[1 4];
    legendLabel=uilabel(mg,'Text','Solid: cut / below     Dotted: geometry above cut','FontSize',10);
    legendLabel.Layout.Row=5; legendLabel.Layout.Column=[1 4];
    materialPanels{k}=struct('Gp',gp,'Gpp',gpp,'metrics',metrics,'interference',warningBox,'legend',legendLabel, ...
        'plotPanel',plotPanel,'plotGrid',plotGrid);
end
ui.Gp=materialPanels{1}.Gp; ui.Gpp=materialPanels{1}.Gpp;
ui.GpB=materialPanels{2}.Gp; ui.GppB=materialPanels{2}.Gpp;
ui.metrics=materialPanels{1}.metrics; ui.metricsB=materialPanels{2}.metrics;
ui.interference=materialPanels{1}.interference; ui.interferenceB=materialPanels{2}.interference;
axSide=axesCompare(1); axTop=axesCompare(2);
axDrive=uiaxes(right); axDrive.Layout.Row=2; axDrive.Layout.Column=1;
axAtt=uiaxes(right); axAtt.Layout.Row=2; axAtt.Layout.Column=2;
for ax=[axesCompare axDrive axAtt]
    disableDefaultInteractivity(ax); ax.Toolbar.Visible='off';
end
capture=uigridlayout(right,[1 4]); capture.Layout.Row=3; capture.Layout.Column=[1 2];
capture.ColumnWidth={120,80,110,'1x'}; capture.Padding=0;
uilabel(capture,'Text','Recording rate (fps)');
ui.fps=uieditfield(capture,'numeric','Value',240,'Limits',[1 240],'ValueChangedFcn',@captureChanged);
uilabel(capture,'Text','Time sampling');
ui.sampling=uidropdown(capture,'Items',{'Camera samples','MRE phase steps'},'Value','MRE phase steps','ValueChangedFcn',@captureChanged);
note=uilabel(right,'Text','','WordWrap','on','FontSize',12);
note.Layout.Row=4; note.Layout.Column=[1 2];
tm=timer('ExecutionMode','fixedSpacing','Period',.08,'BusyMode','drop','TimerFcn',@tick);
app=struct('Figure',F,'Controls',ui,'SideAxes',axSide,'TopAxes',axTop, ...
    'Update',@compute,'Render',@render,'GetSimulation',@getSimulation,'GetComparisons',@getComparisons,'ComparisonAxes',axesCompare,'Close',@closeApp,'Export',@saveResults);
ui.method.Value=c0.sourceMode; ui.containerTop.Value=c0.containerTop;
methodChanged(); compute();

    function value=getComparisons
        value={S,T};
    end
    function value=getSimulation
        value=S;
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
    function c=readControls(index)
        if nargin<1, index=1; end
        c=axisym_defaults; c.f0=ui.f0.Value; c.Gp=1000*ui.Gp.Value;
        c.Gpp=1000*ui.Gpp.Value; c.rho=ui.rho.Value;
        if index==2, c.Gp=1000*ui.GpB.Value; c.Gpp=1000*ui.GppB.Value; end
        c.radius=ui.diameter.Value/2000; c.height=ui.height.Value/1000;
        c.sourceRadius=ui.source.Value/2000; c.pressure=ui.pressure.Value;
        c.model=ui.model.Value; c.excitation=ui.excitation.Value;
        c.burstCycles=ui.cycles.Value;
        c.sourceMode=ui.method.Value; c.containerAmplitude=ui.containerAmplitude.Value*1e-6;
        c.containerTop=ui.containerTop.Value;
    end
    function methodChanged(varargin)
        if busy, return; end
        if strcmp(ui.method.Value,'Vibrating rigid container')
            ui.view.Items={'Container: relative','Container: laboratory'};
            ui.view.Value='Container: relative'; ui.topColor.Value='Axial u_z'; ui.elevation.Value=25;
        else
            ui.view.Items={'Slow: surface + shear','Shear (SV)'};
            ui.view.Value='Shear (SV)'; ui.elevation.Value=25;
        end
        modeControls(); changed();
    end
    function modeControls
        container=strcmp(ui.method.Value,'Vibrating rigid container');
        for child=g.Children'
            row=child.Layout.Row;
            if isscalar(row) && any(row==[9 10]), child.Visible=~container; end
            if isscalar(row) && any(row==[11 12]), child.Visible=container; end
        end
        ui.interference.Visible='on';
        rows=g.RowHeight;
        if container
            rows([9 10 27])={0,0,0}; rows([11 12])={24,24};
            ui.containerAmplitude.Enable='on'; ui.containerTop.Enable='on';
            ui.source.Enable='off'; ui.pressure.Enable='off';
        else
            rows([9 10 27])={24,24,0}; rows([11 12])={0,0};
            ui.source.Enable='on'; ui.pressure.Enable='on';
            ui.containerAmplitude.Enable='off'; ui.containerTop.Enable='off';
        end
        g.RowHeight=rows;
    end
    function changed(varargin)
        if busy, return; end
        stop(tm); ui.play.Text='Play'; dirtyFlag=true;
        updateMetrics(readControls());
        ui.interference.Value={'Assessment pending: click Update fields after changing parameters.'};
        ui.interference.BackgroundColor=[.95 .95 .95];
        ui.interferenceB.Value=ui.interference.Value; ui.interferenceB.BackgroundColor=[.95 .95 .95];
        ui.status.Text='Parameters changed. Click Update fields; displayed maps still show the previous calculation.';
        ui.play.Enable='off'; ui.save.Enable='off';
    end
    function updateMetrics(c)
        for index=1:2
        p=axisym_properties(readControls(index));
        materialPanels{index}.metrics.Value={ ...
            sprintf('At %.1f Hz: shear speed %.3f m/s | wavelength %.1f mm',c.f0,p.speed,1000*p.wavelength), ...
            sprintf('Attenuation %.3f Np/m | 1/e distance %.1f mm',p.alpha,1000*p.decayLength), ...
            sprintf('Loss tangent %.3f | loss angle %.2f deg',p.lossTangent,p.lossAngle), ...
            sprintf('Equivalent damping ratio %.3f (%.1f%%) | viscosity %.3f Pa s',p.dampingRatio,100*p.dampingRatio,p.viscosity)};
        end
        if strcmp(c.sourceMode,'Vibrating rigid container')
            ui.boundary.Value={'SIDE + BOTTOM: bonded, vibrating together', ...
                ['TOP: ' c.containerTop], ...
                'Relative view subtracts rigid translation; it does not isolate shear waves.', ...
                'Full geometry is simulated at every cut depth. Ring spacing may reflect interference.'};
        else
            ui.boundary.Value={'SIDE/BOTTOM: ideal matched exterior; no wall echoes.', ...
                'The cylinder is an observation region in a half-space, not a reflecting container.', ...
                'Changing cut depth only changes the display.'};
        end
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
            container=strcmp(c.sourceMode,'Vibrating rigid container');
            if ~container, assert(c.sourceRadius<c.radius,'Make the phantom wider than the driver.'); end
            ui.status.Text=['Computing: ' c.sourceMode '...']; drawnow;
            c.progress=@progress; newS=axisym_simulate(c);
            cB=readControls(2); cB.progress=@progress;
            if cB.Gp==c.Gp && cB.Gpp==c.Gpp, newT=newS; else, newT=axisym_simulate(cB); end
            newS.interference=axisym_interference(newS); newT.interference=axisym_interference(newT);
            S=newS; T=newT; dirtyFlag=false; frameTime=0; ui.time.Value=0;
            ui.depth.Value=min(ui.depth.Value,c.height*1000); ui.depth.Limits=[0 c.height*1000];
            updateMetrics(c);
            updateWarning(S,ui.interference); updateWarning(T,ui.interferenceB);
            if container
                plot(axDrive,S.driveTime*1000,c.containerAmplitude*1e6*S.drive,'LineWidth',1.2);
                ylabel(axDrive,'Displacement (um)'); title(axDrive,'Prescribed table / container motion');
            else
                plot(axDrive,S.driveTime*1000,c.pressure*S.drive,'LineWidth',1.2);
                ylabel(axDrive,'Pressure (Pa)'); title(axDrive,'Center normal pressure');
            end
            xlabel(axDrive,'Time (ms)'); grid(axDrive,'on');
            d=linspace(0,max(c.height,c.radius),200);
            plot(axAtt,d*1000,exp(-S.properties.alpha*d),d*1000,exp(-T.properties.alpha*d),'LineWidth',1.5);
            legend(axAtt,{'Phantom A','Phantom B'},'Location','northeast');
            xlabel(axAtt,'Propagation distance (mm)'); ylabel(axAtt,'Relative amplitude');
            title(axAtt,'Intrinsic plane shear decay at central frequency'); grid(axAtt,'on');
            render();
            ui.status.Text=sprintf('Ready | %d frequencies | %s. Depth and phase update immediately.',numel(S.frequency),c.excitation);
        catch ME
            dirtyFlag=true; ui.status.Text=['Calculation failed: ' ME.message];
            ui.interference.Value={'Assessment unavailable: field calculation failed.'};
            ui.interferenceB.Value=ui.interference.Value;
            if strcmp(visibility,'on'), uialert(F,ME.message,'Cannot calculate'); else, rethrow(ME); end
        end
    end
    function unlock
        busy=false;
        if ~isvalid(F), return; end
        set(controlsSafe('numeric'),'Enable','on'); set(controlsSafe('dropdown'),'Enable','on');
        modeControls();
        ui.update.Enable='on';
        if ~dirtyFlag && ~isempty(S), ui.play.Enable='on'; ui.save.Enable='on'; end
    end
    function a=controlsSafe(type)
        if strcmp(type,'numeric')
            a=[ui.f0 ui.Gp ui.Gpp ui.GpB ui.GppB ui.rho ui.diameter ui.height ui.source ui.pressure ui.containerAmplitude ui.cycles ui.depth ui.colorLimit ui.azimuth ui.elevation ui.arrowGain];
        else
            a=[ui.method ui.containerTop ui.model ui.excitation ui.view ui.topColor ui.palette];
        end
    end
    function progress(j,n)
        if ~isvalid(F), error('Window closed.'); end
        ui.status.Text=sprintf('Computing frequency %d / %d...',j,n); drawnow;
    end
    function displayChanged(varargin)
        if ~busy && ~dirtyFlag && ~isempty(S), render(); end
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
        if isempty(S) || ~isvalid(F) || dirtyFlag, return; end
        q=recording(frameTime); frameTime=q.time;
        if q.aliasRisk, verdict='CAMERA ALIASING RISK'; else, verdict='Below camera Nyquist limit'; end
        container=strcmp(S.config.sourceMode,'Vibrating rigid container');
        if container
            sourceNote='Rigid container translates axially; gel bonded to sidewall and bottom. Amplitude is container motion, not gun stroke.';
            boundaryNote=['Top: ' S.config.containerTop '. Relative view subtracts rigid translation; full vector response, no P/S filtering.'];
        else
            sourceNote='Smooth zero-rim pressure source (not clamped displacement); radiating fast P motion hidden.';
            boundaryNote='Side/bottom: matched exterior, no wall echoes. MRE phase steps are synchronized samples, not camera frames.';
        end
        note.Text=sprintf(['%s\n' ...
            '%s: %.0f fps, Nyquist %.1f Hz; highest modeled %.1f Hz; %.2f frames / central cycle.\n' ...
            'Playback is slowed. Camera mode samples displacement only (no optical visibility/exposure model). Interior slices are simulation/MRE views.\n' ...
            '%s'],sourceNote, ...
            verdict,q.fps,q.nyquist,q.maxFrequency,q.samplesPerCentralCycle,boundaryNote);
        if q.aliasRisk, note.FontColor=[.7 .2 .05]; else, note.FontColor=[.15 .2 .25]; end
        if strcmp(ui.palette.Value,'Black (awave)')
            map=awave(256);
            background=[0 0 0]; foreground=[1 1 1];
        else
            map=interp1([0 .5 1],[.15 .3 .8;1 1 1;.8 .15 .15],linspace(0,1,257));
            background=[1 1 1]; foreground=[0 0 0];
        end
        if container
            cropLabel='Cut to bottom'; outlineLabel='Solid: cut / below     Dotted: geometry above cut';
        else
            cropLabel='Top to cut'; outlineLabel='Solid: top / cut     Dotted: geometry below cut';
        end
        simulations={S,T}; lim=ui.colorLimit.Value; autoColor=lim==0;
        if autoColor, lim=.001; end
        vectorBound=0;
        for index=1:2
            sim=simulations{index}; [ar,az]=axisym_components(sim,ui.view.Value);
            weights=reshape(abs(sim.coefficient),1,1,[]);
            magnitudeBound=sum(hypot(abs(ar),abs(az)).*weights,3);
            vectorBound=max(vectorBound,max(magnitudeBound,[],'all'));
            if autoColor
                if strcmp(ui.topColor.Value,'Axial u_z'), field=az; else, field=ar; end
                bound=sum(abs(field).*weights,3);
                lim=max(lim,max(bound,[],'all')*1e6);
            end
        end
        arrowScale=ui.arrowGain.Value*min(S.config.radius,S.config.height)*1000/8/max(vectorBound,eps);
        for index=1:2
            sim=simulations{index};
            materialPanels{index}.plotPanel.BackgroundColor=background;
            materialPanels{index}.plotGrid.BackgroundColor=background;
            v=axisym_snapshot(sim,frameTime,ui.depth.Value/1000,ui.view.Value);
            mre_cutaway(axesCompare(index),sim,v,ui.topColor.Value,lim, ...
                ui.azimuth.Value,ui.elevation.Value,map,arrowScale);
            materialPanels{index}.legend.Text=[outlineLabel ' | Vectors magnified'];
            title(axesCompare(index),{sprintf('%s %.1f mm | t = %.1f ms',cropLabel,v.depth*1000,frameTime*1000), ...
                [ui.topColor.Value ' (um) | ' ui.view.Value]},'FontSize',11,'Color',foreground);
        end
        drawnow limitrate;
    end
    function saveResults(varargin)
        if busy || dirtyFlag || isempty(S), return; end
        stop(tm); ui.play.Text='Play';
        if numel(varargin)==1 && (ischar(varargin{1}) || isstring(varargin{1}))
            base=char(varargin{1}); % programmatic export; same writer as Save
        elseif isdeployed
            base=uigetdir(pwd,'Choose a folder for simulation results');
            if isequal(base,0), return; end
        else
            base=fullfile(fileparts(mfilename('fullpath')),'output');
        end
        try
        folder=fullfile(base,['axisymmetric_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'))]);
        [ok,msg]=mkdir(folder); assert(ok,'Cannot create results folder: %s',msg);
        simulation=S; simulations={S,T}; view=struct('time',frameTime,'depth_mm',ui.depth.Value, ...
            'vectorGain',ui.arrowGain.Value,'vectorProjection','Horizontal: in-plane; vertical: radial/axial','palette',ui.palette.Value,'component',ui.view.Value,'topColor',ui.topColor.Value,'colorLimit_um',ui.colorLimit.Value,'azimuth',ui.azimuth.Value,'elevation',ui.elevation.Value, ...
            'recording',recording(frameTime),'samplingMode',ui.sampling.Value); %#ok<NASGU>
        save(fullfile(folder,'simulation.mat'),'simulation','simulations','view','-v7.3');
        exportapp(F,fullfile(folder,'control_panel.png'));
        ui.status.Text=['Saved data and panel: ' folder];
        catch ME
            ui.status.Text=['Save failed: ' ME.message];
            if strcmp(visibility,'on'), uialert(F,ME.message,'Cannot save results'); else, rethrow(ME); end
        end
    end
    function updateWarning(sim,box)
        assessment=sim.interference;
        if assessment.warning
            headline='WARNING: substantial standing-like pattern detected (heuristic).';
            box.BackgroundColor=[1 .90 .74];
        elseif assessment.assessed
            headline='No strong standing signature detected; interference may still occur.';
            box.BackgroundColor=[.95 .95 .95];
        else
            headline='Standing-wave assessment inconclusive; interference is not excluded.';
            box.BackgroundColor=[.95 .95 .95];
        end
        if axisym_is_container(sim.config)
            advice='If needed, increase loss modulus or adjust diameter/height, then Update fields. Higher loss changes wavelength; improvement is not guaranteed.';
        else
            advice='If needed, increase loss modulus or adjust disk diameter. This half-space model has no wall echoes; phantom geometry only changes the viewing region.';
        end
        box.Value={headline,advice};
    end
    function closeApp(varargin)
        if isvalid(tm), stop(tm); delete(tm); end
        if isvalid(F), delete(F); end
    end
end
