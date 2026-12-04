function validate_displacement_vectors(app)
% Analytic vector orientation plus live shared scaling and palette behavior.
c=axisym_defaults; s.config=c; s.r=linspace(0,c.radius,11); s.z=linspace(0,c.height,13)';
[R,Z]=meshgrid(s.r,s.z); v.ur=2*R; v.uz=3*Z; v.depth=.1;
a=mre_cutaway_vectors(s,v,4);
assert(max(abs(a{1}{4}-8*a{1}{1}/1000),[],'all')<1e-12);
assert(max(abs(a{1}{5}-8*a{1}{2}/1000),[],'all')<1e-12);
assert(all(a{1}{6}==0,'all'));
for k=2:3
    assert(max(abs(a{k}{6}-12*a{k}{3}/1000),[],'all')<1e-12);
end
assert(all(a{2}{5}<0,'all') && all(a{3}{4}<0,'all'));
ui=app.Controls; depth=ui.depth.Value; limit=app.ComparisonAxes(1).CLim;
scale=app.ComparisonAxes(1).UserData.vectorScale;
assert(scale==app.ComparisonAxes(2).UserData.vectorScale);
ui.depth.Value=45; app.Render(); assert(app.ComparisonAxes(1).UserData.vectorScale==scale);
ui.arrowGain.Value=2; ui.arrowGain.ValueChangedFcn([],[]);
assert(app.ComparisonAxes(1).UserData.vectorScale==2*scale);
assert(isequal(app.ComparisonAxes(1).CLim,limit));
for palette={'White (blue-white-red)','Black (awave)'}
    ui.palette.Value=palette{1}; app.Render();
    for ax=app.ComparisonAxes
        for arrow=ax.UserData.arrows
            assert(isequal(arrow.Color,ax.XColor) && strcmp(arrow.AutoScale,'off'));
        end
    end
end
ui.arrowGain.Value=0; app.Render();
assert(all(strcmp(get(app.ComparisonAxes(1).UserData.arrows,'Visible'),'off')));
ui.arrowGain.Value=1; ui.depth.Value=depth; app.Render();
fprintf('Displacement vectors passed: analytic projections/signs, shared fixed scale, gain/hide and contrasting colors.\n');
end
