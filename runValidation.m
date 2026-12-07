% runValidation - Runs the 5 parameter investigations and model validation
% checks for popcornModel.m and prints summary tables to the Command Window.

clear; clc;

% Ensure this folder is on the MATLAB path
thisDir = fileparts(mfilename('fullpath'));
if ~isempty(thisDir)
    addpath(thisDir);
end

%% 1. Five Controlled Parameter Investigations (Baseline + Variations)
% Baseline defaults in popcornModel.m:
%   Q_heater = 850 W, m_kernel = 0.10 kg, T_amb = T_init = 25 C,
%   thermostatOn = true (T_set = 188 C, Q_hold = 200 W), fanOn = false

cases = {
    '1A: Thermostat OFF (850W)',  struct('thermostatOn', false);
    '1B: Baseline (Therm ON)',    struct('thermostatOn', true);
    '2A: Setpoint 175 C',         struct('T_set', 175);
    '2C: Setpoint 215 C',         struct('T_set', 215);
    '3B: Fan ON (60% speed)',     struct('fanOn', true, 'fanSpeed', 60);
    '3C: Fan ON (100% speed)',    struct('fanOn', true, 'fanSpeed', 100);
    '4A: Batch Mass 0.06 kg',     struct('m_kernel', 0.06);
    '4C: Batch Mass 0.20 kg',     struct('m_kernel', 0.20);
    '5A: Room Temp 10 C',         struct('T_amb', 10, 'T_init', 10);
    '5C: Room Temp 35 C',         struct('T_amb', 35, 'T_init', 35);
};

fprintf('================ FIVE PARAMETER INVESTIGATIONS ================\n');
fprintf('%-25s | %6s | %5s | %6s | %11s | %5s | %6s | %6s | %5s | %8s\n', ...
    'Case', 'Pop%', 'Burn%', 't95(s)', 'Pk Ta/Tk C', 'Lag C', 'Pk kPa', 'E(kJ)', 'Eff%', 'Err%');
fprintf('%s\n', repmat('-', 1, 105));

for k = 1:size(cases, 1)
    r = popcornModel(cases{k, 2});
    if isnan(r.time_to_95)
        t95Str = 'N/A';
    else
        t95Str = sprintf('%.1f', r.time_to_95);
    end
    fprintf('%-25s | %6.1f | %5.1f | %6s | %5.1f/%5.1f | %5.1f | %6.1f | %6.1f | %5.1f | %.2e\n', ...
        cases{k, 1}, r.final_popped, r.final_burnt, t95Str, ...
        r.peak_T_air, r.peak_T_kernel, max(r.T_air - r.T_kernel), ...
        r.peak_P, r.total_energy_kJ, r.efficiency_pct, r.max_err_pct);
end

%% 2. Quantitative Model Validation Checks
rBase = popcornModel();
rFan  = popcornModel(struct('fanOn', true, 'fanSpeed', 60));
rOff  = popcornModel(struct('thermostatOn', false));

% Closed-system air mass and Ideal Gas Law consistency
p = rBase.params;
m_air = (p.P_init * 1000 * p.V_chamber) / (p.R_air * (p.T_init + 273.15));
igRatio = (rBase.P_kPa * 1000 * p.V_chamber) ./ (m_air * p.R_air * (rBase.T_air + 273.15));
igMaxErrPct = 100 * max(abs(igRatio - 1));

% RK4 step-size convergence check against fine reference (dt = 0.10 s)
r050 = popcornModel(struct('dt', 0.50));
r025 = popcornModel(struct('dt', 0.25));
r010 = popcornModel(struct('dt', 0.10));

e050 = max(abs(interp1(r050.t, r050.T_kernel, r010.t, 'linear') - r010.T_kernel));
e025 = max(abs(interp1(r025.t, r025.T_kernel, r010.t, 'linear') - r010.T_kernel));

fprintf('\n==================== MODEL VALIDATION SUMMARY ====================\n');
fprintf('Closed-system air mass (m_air)           : %.6f kg (%.2f g) [dm/dt = 0]\n', m_air, m_air * 1000);
fprintf('Ideal Gas Law max deviation              : %.2e %%\n', igMaxErrPct);
fprintf('First Law max error (Baseline Therm ON)  : %.2e %%\n', rBase.max_err_pct);
fprintf('First Law max error (Fan ON 60%%)         : %.2e %%\n', rFan.max_err_pct);
fprintf('First Law max error (Stock 850 W OFF)    : %.2e %%\n', rOff.max_err_pct);
fprintf('RK4 convergence vs dt=0.10 s (dt=0.50 s) : %.4f C max |dT_kernel|\n', e050);
fprintf('RK4 convergence vs dt=0.10 s (dt=0.25 s) : %.4f C max |dT_kernel|\n', e025);
