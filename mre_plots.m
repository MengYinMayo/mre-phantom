function mre_plots(R)
c=R.config; nr=numel(c.lossRatios); colors=lines(nr);
fig=figure('Color','w','Position',[50 50 1200 750],'Visible','off');
tiledlayout(2,2,'TileSpacing','compact');
nexttile; plot(R.t,R.drive,'LineWidth',1.4); xlim([0 .35]); grid on;
xlabel('Time (s)'); ylabel('Normalized pressure'); title('Short multitone burst (equal peak traction)');
nexttile; spec=abs(fft(R.drive)); f=(0:numel(spec)-1)*c.fs/numel(spec);
plot(f,spec/max(spec),'LineWidth',1.4); xlim([0 c.maxFrequency]); grid on;
xlabel('Frequency (Hz)'); ylabel('Relative amplitude'); title('Applied burst spectrum');
ff=10:2:180; labels=compose('G''''/G'' at %g Hz = %.2f',c.fref,c.lossRatios);
nexttile; hold on;
for j=1:nr
    k=2*pi*ff.*sqrt(c.rho./mre_modulus(ff,c,c.lossRatios(j)));
    plot(ff,imag(k),'Color',colors(j,:),'LineWidth',1.5);
end
xlabel('Frequency (Hz)'); ylabel('Attenuation (Np/m)'); grid on; legend(labels,'Location','northwest');
title(sprintf('%s: intrinsic shear attenuation',c.model));
nexttile; hold on;
for j=1:nr
    k=2*pi*ff.*sqrt(c.rho./mre_modulus(ff,c,c.lossRatios(j)));
    plot(ff,2*pi*ff./real(k),'Color',colors(j,:),'LineWidth',1.5);
end
xlabel('Frequency (Hz)'); ylabel('Phase speed (m/s)'); grid on; title('Dispersion; G'' held fixed at reference frequency');
print(fig,fullfile(c.outputDir,'excitation_and_material.png'),'-dpng','-r160'); close(fig);
% All panels and frames share the SAME physical color and arrow scales.
lim=max(abs([R.harmonicX(:);R.transientX(:)]))*1e6;
vmax=max(hypot([R.harmonicX(:);R.transientX(:)],[R.harmonicZ(:);R.transientZ(:)]));
arrowScale=5/vmax; % largest arrow = 5 mm in plot coordinates
ix=1:8:numel(R.x); iz=2:3:numel(R.z); [X,Z]=meshgrid(R.x(ix)*1e3,R.z(iz)*1e3);
fig=figure('Color','w','Position',[30 30 1400 650],'Visible','off');
snapshotIndex=max(1,round(numel(c.frameTimes)*.4));
if c.makeGif, frameIndices=1:numel(c.frameTimes); else, frameIndices=snapshotIndex; end
for it=frameIndices
    clf(fig); tl=tiledlayout(2,nr,'TileSpacing','compact','Padding','loose');
    for row=1:2
        for j=1:nr
            if row==1, ux=R.harmonicX(:,:,it,j); uz=R.harmonicZ(:,:,it,j); name='Harmonic';
            else, ux=R.transientX(:,:,it,j); uz=R.transientZ(:,:,it,j); name='Burst'; end
            nexttile; imagesc(R.x*1e3,R.z*1e3,ux*1e6); hold on;
            quiver(X,Z,ux(iz,ix)*arrowScale,uz(iz,ix)*arrowScale,0,'k');
            plot([-1 1]*c.driverWidth*500,[0 0],'k','LineWidth',4);
            axis image; clim([-lim lim]); colorbar;
            xlabel('x (mm)'); ylabel('Depth z (mm)');
            title(sprintf('%s | loss ratio %.2f',name,c.lossRatios(j)));
        end
    end
    colormap(fig,bluewhiteRed(256));
    tl.OuterPosition=[0 0 1 .90];
    annotation(fig,'textbox',[0 .94 1 .04],'String',sprintf('%s displacement | t = %.0f ms | color: u_x (micrometers), arrows: (u_x,u_z)',c.view,c.frameTimes(it)*1e3), ...
        'EdgeColor','none','HorizontalAlignment','center','FontSize',12);
    drawnow;
    if it==snapshotIndex
        print(fig,fullfile(c.outputDir,'vector_comparison.png'),'-dpng','-r160');
    end
    if c.makeGif
        rgb=print(fig,'-RGBImage','-r85');
        [indexed,map]=rgb2ind(rgb,256);
        gifpath=fullfile(c.outputDir,'vector_waves.gif');
        if it==1
            imwrite(indexed,map,gifpath,'gif','LoopCount',inf,'DelayTime',.08);
        else
            imwrite(indexed,map,gifpath,'gif','WriteMode','append','DelayTime',.08);
        end
    end
    if ~c.makeGif && it>=round(numel(c.frameTimes)*.4), break; end
end
close(fig);
% Fig. 5-style phase sequence, common arrow gain across loss conditions.
fig=figure('Color','w','Position',[30 30 1400 750],'Visible','off');
tl=tiledlayout(nr,4,'TileSpacing','compact','Padding','loose');
for j=1:nr
    h=R.harmonic(j);
    if strcmpi(c.view,'shear'), hx=h.sx; hz=h.sz; else, hx=h.ux; hz=h.uz; end
    for p=0:3
        nexttile; ux=real(hx*exp(-1i*p*pi/2)); uz=real(hz*exp(-1i*p*pi/2));
        quiver(X,Z,ux(iz,ix)*arrowScale*2.5,uz(iz,ix)*arrowScale*2.5,0,'k');
        set(gca,'YDir','reverse'); axis equal; xlim(min(c.xView,.06)*[-1000 1000]); ylim([0 min(c.zMax,.08)*1000]);
        title(sprintf('loss %.2f | phase %d deg',c.lossRatios(j),p*90)); xlabel('x (mm)'); ylabel('z (mm)');
    end
end
title(tl,sprintf('Fig. 5-style vector phases | %g Hz | G'' = %g kPa | 2D strip width %g mm',c.fref,c.Gref/1000,c.driverWidth*1000));
print(fig,fullfile(c.outputDir,'vector_phases.png'),'-dpng','-r160'); close(fig);
end
function map=bluewhiteRed(n)
map=interp1([0 .5 1],[.15 .3 .8;1 1 1;.8 .15 .15],linspace(0,1,n));
end
