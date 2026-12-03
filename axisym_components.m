function [ur,uz]=axisym_components(s,component)
switch component
    case 'Container: laboratory'
        ur=s.ur; uz=s.uz;
    case 'Container: relative'
        ur=s.ur; uz=s.relativez;
    case 'Slow: surface + shear'
        assert(isfield(s,'slowr'),'Recompute this older saved simulation to obtain slow fields.');
        ur=s.slowr; uz=s.slowz;
    case 'Shear (SV)'
        ur=s.sr; uz=s.sz;
    case 'Total' % retained for numerical comparisons, not offered by the GUI
        ur=s.ur; uz=s.uz;
    otherwise
        error('Unknown field component.');
end
end
