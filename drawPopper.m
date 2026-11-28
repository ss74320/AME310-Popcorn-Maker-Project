function state = drawPopper(ax, action, data, state)
% drawPopper - Draws and animates the closed-dome popcorn maker in a UIAxes.
%
% Usage:
%   state = drawPopper(ax, 'init')
%   state = drawPopper(ax, 'update', frameStruct, state)

    switch lower(action)
        case 'init'
            cla(ax);
            hold(ax, 'on');
            axis(ax, 'equal');
            xlim(ax, [0 10]);
            ylim(ax, [0 10]);
            ax.XTick = [];
            ax.YTick = [];
            ax.Box = 'off';
            ax.Color = [0.97 0.98 0.99];
            ax.XColor = [0.97 0.98 0.99];
            ax.YColor = [0.97 0.98 0.99];

            % Table shadow
            patch(ax, [1.3 8.7 8.7 1.3], [0.55 0.55 0.9 0.9], [0.88 0.90 0.92], 'EdgeColor', 'none');

            % Glass dome (closed chamber)
            th = linspace(0, pi, 80);
            dx = 5.0 + 3.15 * cos(th);
            dy = 3.2 + 4.35 * sin(th);
            state.hAir = patch(ax, [1.85, dx, 8.15], [3.2, dy, 3.2], [0.88 0.94 1.0], ...
                'EdgeColor', [0.35 0.45 0.55], 'LineWidth', 2.0, 'FaceAlpha', 0.42);

            % Top lid cap
            patch(ax, [4.0 6.0 5.85 4.15], [7.45 7.45 7.95 7.95], [0.22 0.25 0.30], ...
                'EdgeColor', [0.1 0.1 0.12], 'LineWidth', 1.2);
            text(ax, 5.0, 8.22, 'Closed Chamber (Constant Volume)', ...
                'HorizontalAlignment', 'center', 'FontSize', 9, 'FontWeight', 'bold', 'Color', [0.25 0.30 0.38]);

            % Red Dash-style base + handles
            patch(ax, [1.65 8.35 7.95 2.05], [3.20 3.20 0.85 0.85], [0.78 0.16 0.18], ...
                'EdgeColor', [0.48 0.08 0.10], 'LineWidth', 1.6);
            patch(ax, [1.05 1.75 1.75 1.15], [2.85 2.85 2.50 2.50], [0.2 0.22 0.25], 'EdgeColor', 'none');
            patch(ax, [8.25 8.95 8.85 8.25], [2.85 2.85 2.50 2.50], [0.2 0.22 0.25], 'EdgeColor', 'none');

            % Heating plate + sensor + front thermostat display
            state.hPlate = patch(ax, [2.05 7.95 7.95 2.05], [3.05 3.05 3.38 3.38], ...
                [0.45 0.45 0.48], 'EdgeColor', [0.25 0.25 0.28], 'LineWidth', 1.1);
            patch(ax, [4.75 5.25 5.25 4.75], [2.75 2.75 3.05 3.05], [0.95 0.78 0.18], 'EdgeColor', [0.35 0.25 0.05]);
            plot(ax, [5.0 5.0], [2.25 2.75], '-', 'Color', [0.95 0.85 0.25], 'LineWidth', 1.8);

            patch(ax, [3.15 6.85 6.85 3.15], [1.20 1.20 2.28 2.28], [0.12 0.15 0.20], ...
                'EdgeColor', [0.85 0.85 0.88], 'LineWidth', 1.1);
            state.hLED = plot(ax, 3.55, 1.85, 'o', 'MarkerSize', 9, ...
                'MarkerFaceColor', [0.5 0.5 0.5], 'MarkerEdgeColor', 'w');
            state.hModeTxt = text(ax, 3.85, 1.85, 'Thermostat: Ready', ...
                'Color', 'w', 'FontSize', 9, 'FontWeight', 'bold');
            state.hPowTxt = text(ax, 5.0, 1.43, 'Heater: 0 W', ...
                'HorizontalAlignment', 'center', 'Color', [0.82 0.90 1.0], 'FontSize', 8.5);

            % Heat waves
            wy = linspace(3.55, 5.6, 15);
            state.waveX = [3.3, 5.0, 6.7];
            state.waveY = wy;
            state.hWaves = gobjects(1, 3);
            for w = 1:3
                state.hWaves(w) = plot(ax, state.waveX(w) + 0.14*sin(3.5*wy), wy, '-', ...
                    'Color', [0.95 0.45 0.15 0.0], 'LineWidth', 1.6);
            end

            % Smoke circles (only shown when kernels burn)
            state.hSmoke = plot(ax, [4.2 5.0 5.8], [6.4 6.8 6.3], 'o', ...
                'MarkerSize', 24, 'MarkerFaceColor', [0.24 0.24 0.26], ...
                'MarkerEdgeColor', 'none', 'Visible', 'off');

            % 60 kernels inside the bottom of the dome
            rng(42);
            nK = 60;
            state.nK = nK;
            state.baseX = 2.4 + 5.2 * rand(nK, 1);
            state.baseY = 3.52 + 0.50 * rand(nK, 1);
            state.popOrder  = randperm(nK);
            state.burnOrder = randperm(nK);
            state.phase = 2 * pi * rand(nK, 1);
            dxC = abs(state.baseX - 5.0);
            maxY = 3.2 + 4.05 * sqrt(max(0.05, 1 - (dxC / 3.05).^2)) - 0.35;
            state.popY = min(3.65 + 2.95 * rand(nK, 1), maxY);

            state.hUnpop = scatter(ax, state.baseX, state.baseY, 36, ...
                [0.92 0.68 0.12], 'filled', 'MarkerEdgeColor', [0.58 0.38 0.04]);
            state.hPop   = scatter(ax, NaN, NaN, 160, ...
                [1.00 0.97 0.84], 'filled', 'MarkerEdgeColor', [0.85 0.72 0.35]);
            state.hBurn  = scatter(ax, NaN, NaN, 150, ...
                [0.26 0.16 0.08], 'filled', 'MarkerEdgeColor', [0.10 0.06 0.03]);

            % Status banner & readouts at top
            state.hBanner = text(ax, 5.0, 9.45, 'Ready - adjust settings and press Run', ...
                'HorizontalAlignment', 'center', 'FontSize', 10, 'FontWeight', 'bold', ...
                'Color', [0.15 0.25 0.35], 'BackgroundColor', [0.91 0.94 0.98], 'Margin', 4);
            state.hLeft = text(ax, 0.35, 8.75, 'T_air: 25.0 C | T_kernel: 25.0 C', ...
                'HorizontalAlignment', 'left', 'FontSize', 9, 'FontWeight', 'bold', 'Color', [0.18 0.24 0.32]);
            state.hRight = text(ax, 9.65, 8.75, 'P: 101.3 kPa | Popped: 0%', ...
                'HorizontalAlignment', 'right', 'FontSize', 9, 'FontWeight', 'bold', 'Color', [0.18 0.24 0.32]);

            hold(ax, 'off');

        case 'update'
            if isempty(state) || ~isfield(state, 'hAir') || ~isvalid(state.hAir)
                return;
            end

            tNow = data.t;
            Ta   = data.T_air;
            Tk   = data.T_kernel;
            P    = data.P_kPa;
            Qin  = data.Q_in;
            pop  = data.popped_pct;
            burn = data.burnt_pct;

            % Tint air inside dome by temperature
            f = min(max((Ta - 25) / 185, 0), 1);
            if Ta < 180
                col = (1 - f) * [0.86 0.94 1.00] + f * [1.00 0.80 0.45];
            elseif Ta <= 210
                f2 = (Ta - 180) / 30;
                col = (1 - f2) * [1.00 0.80 0.45] + f2 * [1.00 0.55 0.30];
            else
                col = [0.95 0.26 0.22];
            end
            state.hAir.FaceColor = col;
            state.hAir.FaceAlpha = 0.32 + 0.28 * f;

            % Plate glow based on heater wattage
            glow = min(max(Qin / 1000, 0), 1);
            state.hPlate.FaceColor = [0.42 + 0.58*glow, 0.32 + 0.16*(1 - glow), 0.20*(1 - glow)];

            % Thermostat LED
            if data.mode == 0
                state.hLED.MarkerFaceColor = [0.88 0.20 0.20];
                state.hModeTxt.String = 'Thermostat: OFF';
                state.hModeTxt.Color  = [1.00 0.55 0.55];
                state.hPowTxt.String  = sprintf('Heater: %.0f W (Constant)', Qin);
            elseif data.mode == 1
                state.hLED.MarkerFaceColor = [1.00 0.62 0.10];
                state.hModeTxt.String = 'Thermostat: Heating';
                state.hModeTxt.Color  = [1.00 0.86 0.45];
                state.hPowTxt.String  = sprintf('Heater: %.0f W | Target: %.0f C', Qin, data.T_set);
            else
                state.hLED.MarkerFaceColor = [0.18 0.85 0.42];
                state.hModeTxt.String = 'Thermostat: Holding';
                state.hModeTxt.Color  = [0.55 1.00 0.72];
                state.hPowTxt.String  = sprintf('Hold: %.0f W | Target: %.0f C', Qin, data.T_set);
            end

            % Animate convection waves
            wAlpha = min(max((Ta - 50) / 140, 0), 0.85);
            for w = 1:3
                state.hWaves(w).XData = state.waveX(w) + 0.15 * sin(3.4*state.waveY - 6*tNow + w);
                if Ta > 210
                    state.hWaves(w).Color = [0.85 0.12 0.10 wAlpha];
                else
                    state.hWaves(w).Color = [0.95 0.45 0.12 wAlpha];
                end
            end

            % Kernel motion, popping, and burning
            nK = state.nK;
            nPop  = min(nK, round(nK * pop / 100));
            nBurn = min(nK, round(nK * burn / 100));

            isPop  = false(nK, 1);
            isBurn = false(nK, 1);
            if nPop > 0,  isPop(state.popOrder(1:nPop)) = true; end
            if nBurn > 0, isBurn(state.burnOrder(1:nBurn)) = true; end

            amp = 0.04 + 0.18 * min(max((Tk - 80) / 120, 0), 1);
            xNow = state.baseX + amp * sin(4.5*tNow + state.phase);
            yNow = state.baseY + 0.5*amp * abs(cos(5.2*tNow + state.phase));
            if any(isPop)
                yNow(isPop) = state.popY(isPop) + 0.14 * abs(sin(3.5*tNow + state.phase(isPop)));
            end
            xNow = min(max(xNow, 2.25), 7.75);
            yNow = min(max(yNow, 3.48), 7.20);

            setPts(state.hUnpop, xNow(~isPop & ~isBurn), yNow(~isPop & ~isBurn));
            setPts(state.hPop,   xNow(isPop & ~isBurn),  yNow(isPop & ~isBurn));
            setPts(state.hBurn,  xNow(isBurn),           yNow(isBurn));

            if burn > 1.0
                state.hSmoke.Visible = 'on';
                state.hSmoke.XData = [4.1 5.0 5.9] + 0.20*sin(2.5*tNow + [0 2 4]);
                state.hSmoke.YData = [6.2 6.7 6.3] + 0.14*cos(2.0*tNow + [1 3 5]);
            else
                state.hSmoke.Visible = 'off';
            end

            % Update top labels
            state.hLeft.String  = sprintf('T_air: %.1f C  |  T_kernel: %.1f C', Ta, Tk);
            state.hRight.String = sprintf('P: %.1f kPa  |  Popped: %.0f%%', P, pop);

            if Tk >= 210 || burn > 1.0
                state.hBanner.String = sprintf('WARNING: Burning! (%.1f%% burnt)', burn);
                state.hBanner.Color  = [1 1 1];
                state.hBanner.BackgroundColor = [0.82 0.15 0.15];
            elseif Tk >= 180 && Tk <= 200
                state.hBanner.String = sprintf('Ideal Popping Zone (t = %.0f s | %.0f%% popped)', tNow, pop);
                state.hBanner.Color  = [0.06 0.36 0.18];
                state.hBanner.BackgroundColor = [0.84 0.96 0.88];
            else
                state.hBanner.String = sprintf('Heating Up (t = %.0f s | Q_in = %.0f W)', tNow, Qin);
                state.hBanner.Color  = [0.16 0.26 0.42];
                state.hBanner.BackgroundColor = [0.90 0.94 0.99];
            end
    end
end

function setPts(h, x, y)
    if isempty(x)
        h.XData = NaN;
        h.YData = NaN;
    else
        h.XData = x;
        h.YData = y;
    end
end
