%% Run alcohol_model.slx, check results, save plots and a model picture (added Dec 2026)
here = fileparts(mfilename('fullpath'));  cd(here);  addpath(fullfile(here, '..'));
mdl = 'alcohol_model';
if ~exist(fullfile(here, [mdl '.slx']), 'file'), build_alcohol_model; end
alcohol_params;
load_system(mdl);
out = sim(mdl);
outDir = fullfile(here, 'results');  if ~exist(outDir, 'dir'), mkdir(outDir); end
ta = out.adc.Time;  adcS = squeeze(out.adc.Data);  al = squeeze(out.alarm.Data);
tc = out.Cin.Time;  cin = squeeze(out.Cin.Data);
fprintf('\n--- Simulink alcohol detector model ---\n');
fprintf('ADC threshold: %d counts\n', th_adc);
for i = 1:size(tests,1)
    w = ta >= tests(i,1) & ta < tests(i,1) + 25;
    trip = any(diff([al(find(w,1)-1); al(w)]) > 0);
    s = 'no alarm';  if trip, s = 'ALARM'; end
    fprintf('Test at %3.0f s (%.2f mg/L): peak ADC %4d -> %s\n', tests(i,1), tests(i,2), round(max(adcS(w))), s);
end
fprintf('Readings above threshold during warm-up (ignored): %d\n', sum(adcS(ta < ard.lockout) > th_adc));

f = figure('Color','w','Position',[100 100 950 650]);  try, theme(f,'light'); catch, end
tiledlayout(f, 3, 1, 'TileSpacing','compact');
nexttile; plot(tc, cin, 'LineWidth', 1.3); hold on; yline(BrAC_limit, 'r--', 'Legal limit (breath)');
ylim([0 0.42]); ylabel('Alcohol at sensor (mg/L)'); grid on; title('Simulink model: breath tests, ADC reading and alarm');
nexttile; plot(ta, adcS, 'LineWidth', 1.1); hold on; yline(th_adc, 'r--', 'Threshold');
xregion(0, ard.lockout, 'FaceColor', [0.8 0.8 0.8]); ylabel('Arduino ADC'); ylim([0 1.3*max(adcS)]); grid on;
nexttile; stairs(ta, al, 'r', 'LineWidth', 1.5); ylim([-0.1 1.3]);
yticks([0 1]); yticklabels({'OK','ALARM / locked'}); xline(reset_t, 'k:', 'reset'); xlabel('Time (s)'); grid on;
exportgraphics(f, fullfile(outDir, 'alcohol_simulink_results.png'), 'Resolution', 150);
print(['-s' mdl], '-dpng', '-r150', fullfile(outDir, 'alcohol_simulink_model.png'));
