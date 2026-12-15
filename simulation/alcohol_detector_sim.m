%% Alcohol detector: MQ-3 sensor and alarm-logic simulation (added Dec 2026)
% -------------------------------------------------------------------------
% Simulation written in December 2026. It is a simulation-only write-up of
% an Arduino + MQ-3 alcohol detector; it is NOT a copy of original project
% files (none were kept).
%
% What it does
%   1. Models the MQ-3 gas sensor: sensor resistance Rs falls as alcohol
%      concentration rises (power-law fit to the datasheet curve), read
%      through the load resistor as a voltage on a 10-bit Arduino ADC.
%   2. Adds the sensor's slow response, heater warm-up drift and noise.
%   3. Simulates breath tests: a sober person, a person over the limit,
%      and a person just over the limit blowing weakly.
%   4. Runs the Arduino logic: ignore readings during warm-up, alarm when
%      the reading stays above the threshold for 1 s, latch the buzzer
%      and cut the relay (e.g. ignition lock) until reset.
%
% Limit used: India's drink-driving limit of 30 mg alcohol per 100 mL of
% blood (0.03 % BAC), about 0.14 mg/L in breath (2100:1 ratio).
% Sensor constants are typical datasheet-style values, not calibrated data.
%
% Run:  alcohol_detector_sim      (plots are also saved to ./results)
% -------------------------------------------------------------------------
if ~exist('SHOW_FIGS', 'var'), SHOW_FIGS = true; end
clearvars -except SHOW_FIGS
here   = fileparts(mfilename('fullpath'));
outDir = fullfile(here, 'results');
if ~exist(outDir, 'dir'), mkdir(outDir); end
rng(11);

%% 1. Sensor and circuit (assumed)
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

Rs_of_C = @(C) mq.R0 * min(mq.clean, mq.A * max(C, 1e-6).^mq.b);
adc_of_Rs = @(Rs) round(adcN * RL ./ (Rs + RL));
% Threshold: the peak reading a strong 5 s blow at the legal limit gives,
% minus a small margin. (The sensor never settles fully in a 5 s blow.)
dt = 0.1;
th_adc = peak_adc(BrAC_limit, 0.8, mq, Rs_of_C, adc_of_Rs, dt) - 3;

%% 2. Test sequence (100 ms steps)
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

%% 3. Simulate sensor + Arduino logic
Ceff = 0;  adc = zeros(N,1);  alarm = false(N,1);  latched = false;  above = 0;
reset_t = 420;                                       % user presses reset at 7 min
for k = 1:N
    tau  = mq.tauUp;  if Cin(k) < Ceff, tau = mq.tauDn; end
    Ceff = Ceff + dt/tau*(Cin(k) - Ceff);
    Rs   = Rs_of_C(Ceff) * (1 + 1.5*exp(-t(k)/mq.warm));   % cold heater: Rs drifts down to its settled value
    if t(k) < 30, Rs = Rs * (0.008 + 0.992*t(k)/30); end      % power-on dip: Rs very low at first
    adc(k) = min(adcN, max(0, adc_of_Rs(Rs) + round(1.5*randn)));
    % ---- Arduino loop ----
    if t(k) > 120                                       % warm-up lockout (2 min)
        if adc(k) > th_adc, above = above + dt; else, above = 0; end
        if above >= 1.0, latched = true; end
    end
    if abs(t(k) - reset_t) < dt/2, latched = false; end
    alarm(k) = latched;
end

%% 4. Detection sweep: peak ADC vs breath alcohol, for strong and weak blows
Csweep = linspace(0.01, 0.6, 119);
peak = zeros(numel(Csweep), 2);  dil = [0.8 0.45];
for d = 1:2
    for i = 1:numel(Csweep)
        peak(i, d) = peak_adc(Csweep(i), dil(d), mq, Rs_of_C, adc_of_Rs, dt);
    end
end
minDet = nan(1,2);
for d = 1:2, j = find(peak(:,d) > th_adc, 1); if ~isempty(j), minDet(d) = Csweep(j); end, end

fprintf('\n--- Alcohol detector simulation results ---\n');
fprintf('Breath limit used          : %.3f mg/L (0.03 %% BAC)\n', BrAC_limit);
fprintf('ADC threshold              : %d counts\n', th_adc);
for i = 1:size(tests,1)
    w = t >= tests(i,1) & t < tests(i,1) + 25;
    fprintf('Test at %3.0f s (%.2f mg/L): peak ADC %4d -> %s\n', tests(i,1), tests(i,2), max(adc(w)), ...
        ternary(any(diff([alarm(find(w,1)-1); alarm(w)]) > 0), 'ALARM', 'no alarm'));
end
fprintf('Readings above threshold during warm-up (ignored): %d\n', sum(adc(t < 120) > th_adc));
fprintf('Smallest breath level that trips the alarm: %.2f mg/L (strong blow), %.2f mg/L (weak blow)\n', minDet);
% Sensor-to-sensor spread: same threshold, different R0 (datasheet 1-8 MOhm)
fprintf('Same threshold on another sensor (strong blow):\n');
for R0x = [1e6 2e6 4e6 8e6]
    f = @(C) R0x * min(mq.clean, mq.A * max(C, 1e-6).^mq.b);
    pk = arrayfun(@(c) peak_adc(c, 0.8, mq, f, adc_of_Rs, dt), Csweep);
    j = find(pk > th_adc, 1);
    if isempty(j), fprintf('  R0 = %.0f MOhm: never trips below 0.6 mg/L\n', R0x/1e6);
    else, fprintf('  R0 = %.0f MOhm: trips at %.2f mg/L\n', R0x/1e6, Csweep(j)); end
end

%% 5. Plots
vis = 'on'; if ~SHOW_FIGS, vis = 'off'; end
f1 = figure('Color','w','Visible',vis,'Position',[100 100 950 650]); set_light(f1);
tiledlayout(f1, 3, 1, 'TileSpacing','compact');
nexttile; plot(t, Cin, 'LineWidth', 1.3); hold on; yline(BrAC_limit, 'r--', 'Legal limit (breath)');
lbl = {'sober', 'over the limit', 'just over, weak blow'};
for i = 1:size(tests,1), text(tests(i,1), 0.37, lbl{i}, 'FontSize', 8); end
ylim([0 0.42]); ylabel('Alcohol at sensor (mg/L)'); grid on; title('Breath tests: sober, over the limit, weak blow just over the limit');
nexttile; plot(t, adc, 'LineWidth', 1.1); hold on; yline(th_adc, 'r--', 'Threshold');
xregion(0, 120, 'FaceColor', [0.8 0.8 0.8]); text(5, 1.2*max(adc), 'heater warm-up (ignored)', 'FontSize', 8);
ylabel('Arduino ADC'); ylim([0 1.3*max(adc)]); grid on;
nexttile; stairs(t, double(alarm), 'r', 'LineWidth', 1.5); ylim([-0.1 1.3]);
yticks([0 1]); yticklabels({'OK','ALARM / locked'}); xline(reset_t, 'k:', 'reset');
xlabel('Time (s)'); grid on;
exportgraphics(f1, fullfile(outDir, 'alcohol_test_sequence.png'), 'Resolution', 150);

f2 = figure('Color','w','Visible',vis,'Position',[150 150 900 380]); set_light(f2);
tiledlayout(f2, 1, 2, 'TileSpacing','compact');
nexttile; C = logspace(-1.3, 1, 100);
loglog(C, mq.A*C.^mq.b, 'LineWidth', 1.4); grid on; xline(BrAC_limit, 'r--', 'limit');
xlabel('Alcohol (mg/L)'); ylabel('R_s / R_0'); title('MQ-3 sensitivity model');
nexttile; plot(Csweep, peak(:,1), Csweep, peak(:,2), 'LineWidth', 1.3); hold on;
yline(th_adc, 'r--', 'Threshold'); xline(BrAC_limit, 'k:', 'Legal limit');
xlabel('Breath alcohol (mg/L)'); ylabel('Peak ADC reading'); grid on;
legend('Strong blow (80 %)', 'Weak blow (45 %)', 'Location', 'southeast');
title('Does a 5 s blow trip the alarm?');
exportgraphics(f2, fullfile(outDir, 'alcohol_sensitivity.png'), 'Resolution', 150);

%% ---------------------------------------------------------------------
function pk = peak_adc(C, dil, mq, Rs_of_C, adc_of_Rs, dt)
% Highest ADC reading during and after a 5 s blow (warm sensor, no noise).
    Ce = 0; pk = 0;
    for k = 1:round(20/dt)
        Ci = C*dil*(k*dt < 5);
        tau = mq.tauUp; if Ci < Ce, tau = mq.tauDn; end
        Ce = Ce + dt/tau*(Ci - Ce);
        pk = max(pk, adc_of_Rs(Rs_of_C(Ce)));
    end
end

function out = ternary(c, a, b)
    if c, out = a; else, out = b; end
end

function set_light(f)
% Force a light figure theme (MATLAB R2025a+ may default to dark mode).
    try, theme(f, 'light'); catch, end
end
