function validate_comparison(app,folder)
% Exercise independent materials and exact cut-depth geometry in the GUI.
ui=app.Controls;
original=[ui.GpB.Value ui.GppB.Value];
ui.GpB.Value=5; ui.GppB.Value=.8;
ui.GppB.ValueChangedFcn([],[]);
assert(contains(strjoin(ui.interferenceB.Value),'pending'));
assert(strcmp(ui.play.Enable,'off'));
app.Update(); pair=app.GetComparisons();
assert(pair{1}.config.Gp==1000*ui.Gp.Value);
assert(pair{2}.config.Gp==5000 && pair{2}.config.Gpp==800);
for key={'model','rho','radius','height','f0','sourceMode','containerTop','excitation'}
    assert(isequal(pair{1}.config.(key{1}),pair{2}.config.(key{1})));
end
assert(pair{1}.properties.wavelength~=pair{2}.properties.wavelength);
assert(isequal(app.ComparisonAxes(1).CLim,app.ComparisonAxes(2).CLim));
% Arbitrary interior depth, top, bottom: interpolation must be exact.
for depth=[37.3 0 ui.height.Value]
    ui.depth.Value=depth; app.Render();
    for index=1:2
        h=app.ComparisonAxes(index).UserData; sim=pair{index};
        v=axisym_snapshot(sim,0,depth/1000,ui.view.Value);
        assert(max(abs(h.surfaces(1).ZData+depth),[],'all')<1e-10);
        expected=repmat(v.topAxial,size(h.surfaces(1).CData,1),1)*1e6;
        assert(max(abs(h.surfaces(1).CData-expected),[],'all')<1e-10);
        assert(min(h.surfaces(3).ZData,[],'all')==-sim.config.height*1000);
        if depth>0
            assert(strcmp(h.lines(12).LineStyle,':') && all(h.lines(12).ZData==0));
        end
    end
end
ui.depth.Value=70; ui.topColor.Value='Radial u_r'; app.Render();
ui.azimuth.Value=-35; ui.elevation.Value=30; app.Render();
assert(isequal(app.ComparisonAxes(1).View,app.ComparisonAxes(2).View));
ui.topColor.Value='Axial u_z'; ui.azimuth.Value=-45; ui.elevation.Value=25;
app.Render(); exportapp(app.Figure,fullfile(folder,'comparison_panel.png'));
ui.GpB.Value=original(1); ui.GppB.Value=original(2); ui.depth.Value=30; app.Update();
fprintf('Comparison passed: independent materials, shared setup/color/camera, cut interpolation, geometry at top/interior/bottom.\n');
end
