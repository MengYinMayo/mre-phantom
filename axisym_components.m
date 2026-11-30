function [ur,uz]=axisym_components(s,component)
switch component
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
