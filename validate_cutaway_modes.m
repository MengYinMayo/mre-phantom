function validate_cutaway_modes(app,folder)
% Top-pressure geometry and scale must stay consistent across depth/palette.
ui=app.Controls; pair=app.GetComparisons();
assert(strcmp(pair{1}.config.sourceMode,'Top pressure disk'));
limits=app.ComparisonAxes(1).CLim;
for depth=[0 37.3 ui.height.Value]
    ui.depth.Value=depth; app.Render();
    for index=1:2
        ax=app.ComparisonAxes(index); h=ax.UserData;
        assert(isequal(ax.CLim,limits));
        assert(max(h.surfaces(3).ZData,[],'all')==0);
        assert(abs(min(h.surfaces(3).ZData,[],'all')+depth)<1e-10);
        assert(max(abs(h.surfaces(1).ZData+depth),[],'all')<1e-10);
        if depth<ui.height.Value
            assert(strcmp(h.lines(12).LineStyle,':'));
            assert(all(h.lines(12).ZData==-ui.height.Value));
        end
    end
end
ui.depth.Value=45;
for palette={'Black (awave)','White (blue-white-red)'}
    ui.palette.Value=palette{1}; ui.palette.ValueChangedFcn([],[]);
    assert(isequal(app.ComparisonAxes(1).CLim,limits));
    assert(isequal(app.ComparisonAxes(1).Colormap,app.ComparisonAxes(2).Colormap));
    if startsWith(palette{1},'Black')
        assert(isequal(app.ComparisonAxes(1).Colormap,awave(256))); suffix='black';
        background=[0 0 0]; foreground=[1 1 1];
    else
        assert(isequal(app.ComparisonAxes(1).Colormap(129,:),[1 1 1])); suffix='white';
        background=[1 1 1]; foreground=[0 0 0];
    end
    for ax=app.ComparisonAxes
        assert(isequal(ax.Color,background) && isequal(ax.Parent.BackgroundColor,background));
        assert(isequal(ax.XColor,foreground) && isequal(ax.Title.Color,foreground));
        assert(isequal(ax.UserData.lines(1).Color,foreground));
        assert(isequal(ax.UserData.colorbar.Color,foreground));
    end
    exportapp(app.Figure,fullfile(folder,['top_pressure_' suffix '.png']));
end
after=app.GetComparisons(); assert(isequal(pair{1}.slowz,after{1}.slowz));
ui.view.Value='Shear (SV)'; app.Render();
shearLimit=app.ComparisonAxes(1).CLim;
ui.depth.Value=10; app.Render(); assert(isequal(app.ComparisonAxes(1).CLim,shearLimit));
ui.view.Value='Slow: surface + shear'; ui.palette.Value='Black (awave)'; ui.depth.Value=30; app.Render();
fprintf('Cutaway modes passed: top-to-cut geometry, omitted lower outlines, fixed depth/palette scales, both palettes and shear view.\n');
end
