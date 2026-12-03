function yes=axisym_is_container(c)
% Accept the former name when recomputing saved 0.2.0 configurations.
yes=isfield(c,'sourceMode') && any(strcmp(c.sourceMode, ...
    {'Vibrating rigid container','Moving rigid container'}));
end
