function alarm = alcohol_logic(adc, tnow, resetBtn, P)
% Arduino alarm logic, called every 100 ms (added Dec 2026; no original
% sketch exists, this is a reasonable version). Shared by the script and
% the Simulink model. Call "clear alcohol_logic" before a new run.
%   - ignore readings during heater warm-up
%   - alarm when the reading stays above the threshold for P.ard.hold s
%   - latch the buzzer / relay until the reset button is pressed
    persistent above latched
    if isempty(above), above = 0; latched = false; end
    if tnow > P.ard.lockout
        if adc > P.th_adc, above = above + P.dt; else, above = 0; end
        if above >= P.ard.hold - 1e-9, latched = true; end
    end
    if resetBtn > 0.5, latched = false; end
    alarm = double(latched);
end
