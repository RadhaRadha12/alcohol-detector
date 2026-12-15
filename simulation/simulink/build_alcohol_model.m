%% Build alcohol_model.slx programmatically (added Dec 2026)
% Breath tests -> MQ-3 sensing layer (slow, asymmetric response, heater
% warm-up) -> load-resistor divider -> Arduino 10-bit ADC -> alarm logic
% (alcohol_logic.m, shared with the script) -> buzzer and relay.
% Run once, then run_alcohol_model.
mdl  = 'alcohol_model';
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, '..'));
if bdIsLoaded(mdl), close_system(mdl, 0); end
if exist(fullfile(here, [mdl '.slx']), 'file'), delete(fullfile(here, [mdl '.slx'])); end
new_system(mdl);  open_system(mdl);
set_param(mdl, 'PreLoadFcn', 'addpath(fullfile(fileparts(get_param(bdroot,''FileName'')), ''..'')); alcohol_params;', ...
    'InitFcn', 'alcohol_params;', 'StopTime', '600', 'SolverType', 'Fixed-step', 'Solver', 'ode4', ...
    'FixedStep', 'dt', 'ReturnWorkspaceOutputs', 'on');
evalin('base', 'alcohol_params');

%% --- Breath tests ---
add_block('simulink/Sources/Clock', [mdl '/Clock'], 'Position', [30 110 60 140]);
add_block('simulink/Lookup Tables/1-D Lookup Table', [mdl '/Breath tests'], 'Table', 'Cin', ...
    'BreakpointsForDimension1', 't', 'InterpMethod', 'Flat', 'Position', [110 40 190 90]);
add_line(mdl, 'Clock/1', 'Breath tests/1', 'autorouting', 'smart');

%% --- MQ-3 sensor ---
add_mfb(mdl, 'Gas reaching sensing layer', [ ...
'function dCe = gas(Cin, Ce, P)' newline ...
'% Alcohol at the SnO2 layer follows the breath slowly: fast rise (tauUp),' newline ...
'% slow recovery (tauDn) as the gas leaves the sensor.' newline ...
'tau = P.mq.tauUp;  if Cin < Ce, tau = P.mq.tauDn; end' newline ...
'dCe = (Cin - Ce)/tau;' newline], [250 40 400 110], {'P'});
add_block('simulink/Continuous/Integrator', [mdl '/Ce'], 'Position', [450 60 480 90]);
add_line(mdl, 'Breath tests/1', 'Gas reaching sensing layer/1');
add_line(mdl, 'Gas reaching sensing layer/1', 'Ce/1');
add_line(mdl, 'Ce/1', 'Gas reaching sensing layer/2', 'autorouting', 'smart');
add_mfb(mdl, 'MQ-3 sensing layer Rs', [ ...
'function Rs = mq3(Ce, t, P)' newline ...
'% Rs/R0 = A*C^b (datasheet curve), capped at the clean-air value,' newline ...
'% plus heater warm-up drift and the power-on dip of a cold sensor.' newline ...
'Rs = P.mq.R0 * min(P.mq.clean, P.mq.A * max(Ce, 1e-6)^P.mq.b);' newline ...
'Rs = Rs * (1 + 1.5*exp(-t/P.mq.warm));' newline ...
'if t < 30, Rs = Rs * (0.008 + 0.992*t/30); end' newline], [540 50 690 120], {'P'});
add_line(mdl, 'Ce/1', 'MQ-3 sensing layer Rs/1');
add_line(mdl, 'Clock/1', 'MQ-3 sensing layer Rs/2', 'autorouting', 'smart');

%% --- Load resistor and Arduino ADC ---
add_block('simulink/User-Defined Functions/Fcn', [mdl '/RL divider (AOUT)'], ...
    'Expr', 'Vc*RL/(u(1) + RL)', 'Position', [740 65 860 105]);
add_line(mdl, 'MQ-3 sensing layer Rs/1', 'RL divider (AOUT)/1');
add_block('simulink/Math Operations/Gain', [mdl '/ADC counts per volt'], 'Gain', 'adcN/Vc', 'Position', [900 65 950 105]);
add_block('simulink/Sources/Random Number', [mdl '/ADC noise'], 'Variance', '1.5^2', 'Seed', '31', ...
    'SampleTime', 'dt', 'Position', [900 140 950 170]);
add_block('simulink/Math Operations/Sum', [mdl '/Sum'], 'Inputs', '++', 'Position', [990 75 1010 115]);
add_block('simulink/Discontinuities/Quantizer', [mdl '/10-bit ADC'], 'QuantizationInterval', '1', 'Position', [1040 75 1080 115]);
add_block('simulink/Discontinuities/Saturation', [mdl '/0-1023 range'], 'UpperLimit', 'adcN', 'LowerLimit', '0', ...
    'Position', [1100 75 1140 115]);
add_block('simulink/Discrete/Zero-Order Hold', [mdl '/analogRead A0'], 'SampleTime', 'dt', ...
    'Position', [1200 75 1240 115]);
add_line(mdl, 'RL divider (AOUT)/1', 'ADC counts per volt/1');
add_line(mdl, 'ADC counts per volt/1', 'Sum/1');
add_line(mdl, 'ADC noise/1', 'Sum/2', 'autorouting', 'smart');
add_line(mdl, 'Sum/1', '10-bit ADC/1');
add_line(mdl, '10-bit ADC/1', '0-1023 range/1');
add_line(mdl, '0-1023 range/1', 'analogRead A0/1');

%% --- Reset button and Arduino logic ---
add_block('simulink/Sources/Step', [mdl '/Reset pressed'], 'Time', 'reset_t', 'SampleTime', 'dt', 'Position', [980 220 1010 250]);
add_block('simulink/Sources/Step', [mdl '/Reset released'], 'Time', 'reset_t + dt', 'SampleTime', 'dt', 'Position', [980 300 1010 330]);
add_block('simulink/Math Operations/Sum', [mdl '/Reset button'], 'Inputs', '+-', 'Position', [1100 250 1120 300]);
add_line(mdl, 'Reset pressed/1', 'Reset button/1');
add_line(mdl, 'Reset released/1', 'Reset button/2');
add_block('simulink/Discrete/Zero-Order Hold', [mdl '/millis()'], 'SampleTime', 'dt', 'Position', [1180 160 1220 190]);
add_line(mdl, 'Clock/1', 'millis()/1', 'autorouting', 'smart');
add_mfb(mdl, 'Arduino alarm logic', [ ...
'function alarm = ard(adc, tnow, resetBtn, P)' newline ...
'% Warm-up lockout, 1 s above threshold, latch until reset.' newline ...
'% Code in alcohol_logic.m, shared with alcohol_detector_sim.m.' newline ...
'alarm = alcohol_logic(adc, tnow, resetBtn, P);' newline], [1280 80 1420 180], {'P'});
add_line(mdl, 'analogRead A0/1', 'Arduino alarm logic/1');
add_line(mdl, 'millis()/1', 'Arduino alarm logic/2');
add_line(mdl, 'Reset button/1', 'Arduino alarm logic/3', 'autorouting', 'smart');
add_block('simulink/Math Operations/Gain', [mdl '/Buzzer + relay'], 'Gain', '1', 'Position', [1470 110 1520 150]);
add_line(mdl, 'Arduino alarm logic/1', 'Buzzer + relay/1');

%% --- Logging ---
sigs = {'Cin','Breath tests/1'; 'Ce','Ce/1'; 'Rs','MQ-3 sensing layer Rs/1'; ...
        'adc','analogRead A0/1'; 'alarm','Buzzer + relay/1'};
for k = 1:size(sigs,1)
    b = [mdl '/log_' sigs{k,1}];
    add_block('simulink/Sinks/To Workspace', b, 'VariableName', sigs{k,1}, 'SaveFormat', 'Timeseries', ...
        'Position', [1600 250+55*k 1660 270+55*k]);
    add_line(mdl, sigs{k,2}, ['log_' sigs{k,1} '/1'], 'autorouting', 'smart');
end
a = Simulink.Annotation([mdl '/Alcohol detector: MQ-3, load resistor, Arduino ADC and alarm logic (added Dec 2026, simulation only)']);
a.Position = [30 600 800 620];
save_system(mdl, fullfile(here, [mdl '.slx']));
fprintf('Saved %s\n', fullfile(here, [mdl '.slx']));

function add_mfb(mdl, name, code, pos, params)
    blk = [mdl '/' name];
    add_block('simulink/User-Defined Functions/MATLAB Function', blk, 'Position', pos);
    ch = sfroot().find('-isa', 'Stateflow.EMChart', 'Path', blk);
    ch.Script = code;
    for k = 1:numel(params)
        d = ch.find('-isa', 'Stateflow.Data', 'Name', params{k});
        d.Scope = 'Parameter';
    end
end
