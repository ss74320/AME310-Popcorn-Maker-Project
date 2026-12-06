function plotResults(plotType, varargin)
% plotResults - Draw the requested graph on existing MATLAB UI axes.
% varargin holds the additional inputs, which depend on the plot type.
% Usage:
%   plotResults('temp', ax, res, k)
%   plotResults('pop', ax, res, k)
%   plotResults('energy', ax, res, k)
%   plotResults('compare', axT, axP, axQ, a, b)
% res is a simulation result; k is the current animation frame.

    switch lower(plotType)
        case 'temp'
            plotTemperature(varargin{1}, varargin{2}, varargin{3});
        case 'pop'
            plotPoppingPressure(varargin{1}, varargin{2}, varargin{3});
        case 'energy'
            plotEnergy(varargin{1}, varargin{2}, varargin{3});
        case 'compare'
            plotComparison(varargin{1}, varargin{2}, varargin{3}, ...
                varargin{4}, varargin{5});
        otherwise
            error('plotResults:InvalidType', 'Unknown plot type.');
    end
end

%% Temperature graph
function plotTemperature(ax, res, k)
    % Clear the old frame and allow several graphics on the same axes.
    cla(ax);
    hold(ax, 'on');
    tMax = res.t(end);
    yTop = max(250, ceil(max(res.T_air(1:k)) / 20) * 20 + 20);

    % Draw the shaded popping and burning temperature regions.
    patch(ax, [0 tMax tMax 0], [180 180 200 200], [0.82 0.96 0.85], ...
        'EdgeColor', 'none', 'FaceAlpha', 0.55, 'DisplayName', 'Popping Zone (180-200 C)');
    patch(ax, [0 tMax tMax 0], [210 210 yTop yTop], [0.98 0.82 0.82], ...
        'EdgeColor', 'none', 'FaceAlpha', 0.55, 'DisplayName', 'Burn Zone (>210 C)');

    % Show the thermostat target only when the controller is enabled.
    if res.params.thermostatOn
        yline(ax, res.params.T_set, '--', 'Color', [0.12 0.56 0.28], ...
            'LineWidth', 1.3, 'DisplayName', sprintf('Setpoint (%.0f C)', res.params.T_set));
    end

    % Plot samples from the beginning through the current frame.
    plot(ax, res.t(1:k), res.T_air(1:k), '-', 'Color', [0.85 0.28 0.14], ...
        'LineWidth', 2.0, 'DisplayName', 'Air Temp');
    plot(ax, res.t(1:k), res.T_kernel(1:k), '-', 'Color', [0.10 0.42 0.78], ...
        'LineWidth', 2.2, 'DisplayName', 'Kernel Temp');

    xlim(ax, [0 tMax]);
    ylim(ax, [0 yTop]);
    xlabel(ax, 'Time [s]');
    ylabel(ax, 'Temperature [^\circC]');
    title(ax, 'Air & Kernel Temperature vs. Time');
    grid(ax, 'on');
    legend(ax, 'Location', 'northwest', 'FontSize', 8);
    hold(ax, 'off');
end

%% Popping and pressure graph
function plotPoppingPressure(ax, res, k)
    tMax = res.t(end);
    % Clear both sides of the dual y-axis plot.
    yyaxis(ax, 'right');
    cla(ax);
    yyaxis(ax, 'left');
    cla(ax);

    % Left axis: percentage of kernels popped and burnt.
    plot(ax, res.t(1:k), res.popped_pct(1:k), '-', 'Color', [0.14 0.62 0.32], ...
        'LineWidth', 2.2, 'DisplayName', 'Popped [%]');
    hold(ax, 'on');
    plot(ax, res.t(1:k), res.burnt_pct(1:k), '-', 'Color', [0.78 0.16 0.16], ...
        'LineWidth', 2.0, 'DisplayName', 'Burnt [%]');
    ylim(ax, [0 105]);
    ylabel(ax, 'Popped / Burnt [%]');
    ax.YColor = [0.12 0.45 0.24];
    hold(ax, 'off');

    % Right axis: chamber pressure in kPa.
    yyaxis(ax, 'right');
    plot(ax, res.t(1:k), res.P_kPa(1:k), '--', 'Color', [0.46 0.22 0.68], ...
        'LineWidth', 1.9, 'DisplayName', 'Pressure [kPa]');
    ylim(ax, [95 max(185, ceil(max(res.P_kPa(1:k)) / 10) * 10 + 10)]);
    ylabel(ax, 'Chamber Pressure [kPa]');
    ax.YColor = [0.46 0.22 0.68];
    xlim(ax, [0 tMax]);
    xlabel(ax, 'Time [s]');
    title(ax, 'Popping Progress & Chamber Pressure');
    grid(ax, 'on');
    legend(ax, 'Location', 'northwest', 'FontSize', 8);
end

%% First Law energy graph
function plotEnergy(ax, res, k)
    cla(ax);
    hold(ax, 'on');
    % Collect cumulative energies at frame k and convert J to kJ.
    vals = [res.E_in(k), res.dU_air_plate(k), res.dU_kernel(k), ...
        res.E_pop(k), res.E_loss(k)] / 1000;
    labels = {'Total input', '\DeltaU_{air}', '\DeltaU_{kern}', 'Q_{pop}', 'Q_{loss}'};
    cats = categorical(labels);
    cats = reordercats(cats, labels);

    % Each row of CData specifies the RGB color of one bar.
    b = bar(ax, cats, vals, 0.58);
    b.FaceColor = 'flat';
    b.CData = [0.20 0.48 0.82; 0.92 0.58 0.20; 0.22 0.70 0.42; ...
        0.95 0.78 0.18; 0.65 0.30 0.32];

    % Write the numerical energy value above each bar.
    for j = 1:numel(vals)
        text(ax, cats(j), vals(j) + max(vals(1) * 0.04, 1.5), sprintf('%.1f', vals(j)), ...
            'HorizontalAlignment', 'center', 'FontSize', 8.5, 'FontWeight', 'bold');
    end
    ylabel(ax, 'Energy [kJ]');
    title(ax, sprintf('First Law Energy Balance (Err: %.4f%%)', res.energy_err_pct(k)));
    ylim(ax, [0 max(vals(1) * 1.2, 10)]);
    grid(ax, 'on');
    hold(ax, 'off');
end

%% Compare two complete simulations
function plotComparison(axT, axP, axQ, a, b)
    % Use the longer simulation duration for all three graphs.
    tMax = max(a.t(end), b.t(end));
    plotCompareTemperature(axT, a, b, tMax);
    plotComparePopping(axP, a, b, tMax);
    plotComparePowerPressure(axQ, a, b, tMax);
end

function plotCompareTemperature(axT, a, b, tMax)
    cla(axT);
    hold(axT, 'on');
    yTop = max([250, max(a.T_air), max(b.T_air)]) + 15;
    patch(axT, [0 tMax tMax 0], [180 180 200 200], [0.82 0.96 0.85], 'EdgeColor', 'none', 'FaceAlpha', 0.45, 'DisplayName', 'Popping Zone');
    patch(axT, [0 tMax tMax 0], [210 210 yTop yTop], [0.98 0.82 0.82], 'EdgeColor', 'none', 'FaceAlpha', 0.45, 'DisplayName', 'Burn Zone');
    % Solid lines show kernel temperature; dotted lines show air temperature.
    plot(axT, a.t, a.T_kernel, '-', 'Color', [0.85 0.16 0.16], 'LineWidth', 2.2, 'DisplayName', 'Case A (Kernel)');
    plot(axT, a.t, a.T_air, ':', 'Color', [0.85 0.16 0.16], 'LineWidth', 1.4, 'DisplayName', 'Case A (Air)');
    plot(axT, b.t, b.T_kernel, '-', 'Color', [0.10 0.58 0.30], 'LineWidth', 2.2, 'DisplayName', 'Case B (Kernel)');
    plot(axT, b.t, b.T_air, ':', 'Color', [0.10 0.58 0.30], 'LineWidth', 1.4, 'DisplayName', 'Case B (Air)');
    xlim(axT, [0 tMax]);
    ylim(axT, [0 yTop]);
    xlabel(axT, 'Time [s]');
    ylabel(axT, 'Temperature [^\circC]');
    title(axT, 'Temperature Comparison');
    grid(axT, 'on');
    legend(axT, 'Location', 'northwest', 'FontSize', 8);
    hold(axT, 'off');
end

function plotComparePopping(axP, a, b, tMax)
    cla(axP);
    hold(axP, 'on');
    % Solid lines show popping; dashed lines show burning.
    plot(axP, a.t, a.popped_pct, '-', 'Color', [0.85 0.16 0.16], 'LineWidth', 2.1, 'DisplayName', 'Case A Popped');
    plot(axP, a.t, a.burnt_pct, '--', 'Color', [0.55 0.08 0.08], 'LineWidth', 1.9, 'DisplayName', 'Case A Burnt');
    plot(axP, b.t, b.popped_pct, '-', 'Color', [0.10 0.58 0.30], 'LineWidth', 2.1, 'DisplayName', 'Case B Popped');
    plot(axP, b.t, b.burnt_pct, '--', 'Color', [0.05 0.35 0.18], 'LineWidth', 1.9, 'DisplayName', 'Case B Burnt');
    xlim(axP, [0 tMax]);
    ylim(axP, [0 105]);
    xlabel(axP, 'Time [s]');
    ylabel(axP, 'Kernels [%]');
    title(axP, 'Popped vs. Burnt Comparison');
    grid(axP, 'on');
    legend(axP, 'Location', 'southeast', 'FontSize', 8);
    hold(axP, 'off');
end

function plotComparePowerPressure(axQ, a, b, tMax)
    yyaxis(axQ, 'right');
    cla(axQ);
    yyaxis(axQ, 'left');
    cla(axQ);
    % Stair-step plots show changes in commanded heater power.
    stairs(axQ, a.t, a.P_total, '-', 'Color', [0.85 0.16 0.16], 'LineWidth', 1.8, 'DisplayName', 'Case A Power [W]');
    hold(axQ, 'on');
    stairs(axQ, b.t, b.P_total, '-', 'Color', [0.10 0.58 0.30], 'LineWidth', 2.0, 'DisplayName', 'Case B Power [W]');
    ylabel(axQ, 'Heater Power [W]');
    ylim(axQ, [0 max([a.P_total; b.P_total]) * 1.15]);
    hold(axQ, 'off');

    % Plot both pressure histories on the right y-axis.
    yyaxis(axQ, 'right');
    plot(axQ, a.t, a.P_kPa, ':', 'Color', [0.60 0.15 0.55], 'LineWidth', 1.7, 'DisplayName', 'Case A Pressure [kPa]');
    hold(axQ, 'on');
    plot(axQ, b.t, b.P_kPa, '-.', 'Color', [0.20 0.40 0.80], 'LineWidth', 1.7, 'DisplayName', 'Case B Pressure [kPa]');
    ylabel(axQ, 'Chamber Pressure [kPa]');
    ylim(axQ, [95 max([a.P_kPa; b.P_kPa]) + 15]);
    xlim(axQ, [0 tMax]);
    xlabel(axQ, 'Time [s]');
    title(axQ, 'Heater Power & Pressure Comparison');
    grid(axQ, 'on');
    legend(axQ, 'Location', 'northwest', 'FontSize', 7.5);
    hold(axQ, 'off');
end
