%% Shared parameters for alcohol_detector_sim.m and simulink/alcohol_model.slx (added Dec 2026)
% Not part of any original project files. Sensor constants are typical
% datasheet-style values, not calibrated data.
rng(11);

%% Sensor and circuit (assumed)
% Datasheet (Hanwei MQ-3): RL = 200 kOhm (100-470k), Rs = 1-8 MOhm at
% 0.4 mg/L, R0 is defined as Rs at 0.4 mg/L, slope Rs(1)/Rs(0.4) <= 0.6.
mq.R0     = 2e6;           % Rs at 0.4 mg/L alcohol [ohm]; varies 1-8 MOhm between sensors
mq.b      = -0.67;         % slope of the log-log curve (gives Rs(1)/Rs(0.4) = 0.54)
mq.A      = 0.4^(-mq.b);   % so that Rs/R0 = 1 exactly at 0.4 mg/L
mq.clean  = 60;            % Rs/R0 in clean air (datasheet ~60)
mq.tauUp  = 4;             % response time constant [s]
mq.tauDn  = 25;            % recovery time constant [s]
mq.warm   = 90;            % heater warm-up drift time constant [s]
RL   = 200e3;              % load resistor [ohm]
Vc   = 5.0;                % supply [V]
adcN = 1023;
BrAC_limit = 0.03 / 0.21;  % breath limit [mg/L] ~0.143

Rs_of_C   = @(C) mq.R0 * min(mq.clean, mq.A * max(C, 1e-6).^mq.b);
adc_of_Rs = @(Rs) round(adcN * RL ./ (Rs + RL));
% Threshold: the peak reading a strong 5 s blow at the legal limit gives,
% minus a small margin. (The sensor never settles fully in a 5 s blow.)
dt = 0.1;
th_adc = alcohol_peak_adc(BrAC_limit, 0.8, mq, Rs_of_C, adc_of_Rs, dt) - 3;

%% Arduino logic (assumed: there is no original sketch)
ard.lockout = 120;          % ignore readings for the first 2 min (heater warm-up) [s]
ard.hold    = 1.0;          % reading must stay above threshold this long [s]

%% Test sequence (100 ms steps)
t = (0:dt:600)';  N = numel(t);
% breath concentration reaching the sensor [mg/L]: 5 s blows
% (blowing straight at the sensor dilutes breath to about 80 %)
tests = [ 150  0.00  0.8   % sober
          290  0.40  0.8   % clearly over the limit (~0.08 % BAC)
          450  0.16  0.45 ];% just over the limit, weak blow from a distance
Cin = zeros(N,1);
for i = 1:size(tests,1)
    on = t >= tests(i,1) & t < tests(i,1) + 5;
    Cin(on) = tests(i,2) * tests(i,3);
end
reset_t = 420;              % user presses reset at 7 min

%% One struct for the Simulink MATLAB Function blocks
P = struct('mq', mq, 'RL', RL, 'Vc', Vc, 'adcN', adcN, 'th_adc', th_adc, 'ard', ard, 'dt', dt);
