function out = dormChallenges(action, arg1, arg2)
% dormChallenges - Student Dorm Party missions and pass/fail grading.
%
% Usage:
%   challenges = dormChallenges('list');
%   result     = dormChallenges('grade', simResult, challenge);

    switch lower(action)
        case 'list'
            % Challenge 1: Movie Night (turn on the thermostat to stop burning!)
            c1.id     = 1;
            c1.name   = '1. Dorm Movie Night';
            c1.desc   = ['Your roommates want popcorn for movie night, but the regular 850 W ' ...
                         'Dash popper has no thermostat and keeps burning everything past 210 C. ' ...
                         'Turn on the thermostat and dial in a safe setpoint!'];
            c1.hint   = 'Turn the thermostat ON and keep the setpoint near 185-190 C with ~200 W hold power.';
            c1.m_kernel = 0.10;
            c1.T_amb    = 25;
            c1.start    = struct('Q_heater', 850, 'thermostatOn', false, 'T_set', 188, 'Q_hold', 200);
            c1.targets  = struct('minPop', 95, 'maxBurn', 1.0, 'maxTime', 210, 'maxEnergy', 150, 'maxTemp', 208, 'maxP', 175);

            % Challenge 2: Study Group Snack (Eco energy limit)
            c2.id     = 2;
            c2.name   = '2. Late-Night Study Snack (Eco Mode)';
            c2.desc   = ['Make a standard 0.10 kg batch for your study group while using less than ' ...
                         '122 kJ of electricity (the stock popper wastes 204 kJ!). Keep it unburnt ' ...
                         'and at least 95% popped.'];
            c2.hint   = 'Lower the thermostat setpoint to ~185 C and reduce hold power to ~180-190 W.';
            c2.m_kernel = 0.10;
            c2.T_amb    = 25;
            c2.start    = struct('Q_heater', 850, 'thermostatOn', true, 'T_set', 198, 'Q_hold', 300);
            c2.targets  = struct('minPop', 95, 'maxBurn', 0.5, 'maxTime', 225, 'maxEnergy', 122, 'maxTemp', 202, 'maxP', 165);

            % Challenge 3: Game Night (Big batch rush)
            c3.id     = 3;
            c3.name   = '3. Game Night (Big Batch)';
            c3.desc   = ['A bunch of friends came over for game night and you loaded 0.20 kg of kernels. ' ...
                         'Because the larger mass takes more heat to warm up, tune your heater and ' ...
                         'thermostat to reach 95% popped under 195 s without burning.'];
            c3.hint   = 'Raise heater power (~1050-1150 W) so it heats up faster, and set the thermostat around 190-193 C.';
            c3.m_kernel = 0.20;
            c3.T_amb    = 25;
            c3.start    = struct('Q_heater', 850, 'thermostatOn', true, 'T_set', 180, 'Q_hold', 150);
            c3.targets  = struct('minPop', 95, 'maxBurn', 1.0, 'maxTime', 195, 'maxEnergy', 180, 'maxTemp', 208, 'maxP', 172);

            % Challenge 4: Chilly Balcony Party (Cold ambient air)
            c4.id     = 4;
            c4.name   = '4. Chilly Rooftop / Balcony Party';
            c4.desc   = ['It is only 10 C outside, so heat leaks out of the chamber much faster! ' ...
                         'Adjust your heater and hold wattage so the kernels do not stall below ' ...
                         '180 C and still finish popping under 190 s.'];
            c4.hint   = 'Cold air increases heat loss to the room. Increase heater power (~1000 W) and hold power (~220 W).';
            c4.m_kernel = 0.12;
            c4.T_amb    = 10;
            c4.start    = struct('Q_heater', 750, 'thermostatOn', true, 'T_set', 182, 'Q_hold', 140);
            c4.targets  = struct('minPop', 95, 'maxBurn', 1.0, 'maxTime', 190, 'maxEnergy', 165, 'maxTemp', 208, 'maxP', 172);

            out = [c1, c2, c3, c4];

        case 'grade'
            res = arg1;
            ch  = arg2;
            tgt = ch.targets;

            % Compare against running the same batch with thermostat OFF
            pBase = res.params;
            pBase.thermostatOn = false;
            resBase = popcornModel(pBase);
            savedPct = 100 * (resBase.total_energy_kJ - res.total_energy_kJ) / max(resBase.total_energy_kJ, 1);

            % Check each engineering requirement
            okPop    = res.final_popped   >= tgt.minPop;
            okBurn   = res.final_burnt    <= tgt.maxBurn;
            okTime   = ~isnan(res.time_to_95) && (res.time_to_95 <= tgt.maxTime);
            okEnergy = res.total_energy_kJ <= tgt.maxEnergy;
            okTemp   = res.peak_T_kernel  <= tgt.maxTemp;
            okPress  = res.peak_P         <= tgt.maxP;

            passed = okPop && okBurn && okTime && okEnergy && okTemp && okPress;

            if isnan(res.time_to_95)
                tStr = 'Did not hit 95%';
            else
                tStr = sprintf('%.1f s', res.time_to_95);
            end

            tableData = {
                'Popped Kernels',     sprintf('%.1f %%', res.final_popped),    sprintf('>= %d %%', tgt.minPop),     pf(okPop);
                'Burnt Kernels',      sprintf('%.1f %%', res.final_burnt),     sprintf('<= %.1f %%', tgt.maxBurn),  pf(okBurn);
                'Time to 95% Popped', tStr,                                    sprintf('<= %d s', tgt.maxTime),     pf(okTime);
                'Energy Used',        sprintf('%.1f kJ', res.total_energy_kJ), sprintf('<= %d kJ', tgt.maxEnergy),  pf(okEnergy);
                'Peak Kernel Temp',   sprintf('%.1f C', res.peak_T_kernel),    sprintf('<= %d C', tgt.maxTemp),     pf(okTemp);
                'Peak Pressure',      sprintf('%.1f kPa', res.peak_P),         sprintf('<= %d kPa', tgt.maxP),      pf(okPress);
                'Energy Balance Err', sprintf('%.4f %%', res.max_err_pct),     '< 0.50 %',                          pf(res.max_err_pct < 0.5)
            };

            % Feedback explaining what happened thermodynamically
            notes = {};
            if ~res.params.thermostatOn
                notes{end+1} = 'Thermostat is OFF, so the constant heater pushed temperature past 210 C and burnt the batch.';
            end
            if ~okBurn || ~okTemp
                notes{end+1} = sprintf('Kernels got too hot (peak %.1f C). Try lowering the thermostat setpoint or hold power.', res.peak_T_kernel);
            end
            if ~okPop
                notes{end+1} = sprintf('Only %.1f%% popped. Raise the setpoint into 185-192 C or increase hold power.', res.final_popped);
            end
            if ~okTime && okPop
                notes{end+1} = sprintf('Too slow (%s). Increase heater power to shorten the heat-up time.', tStr);
            end
            if ~okEnergy
                notes{end+1} = sprintf('Used %.1f kJ (limit %d kJ). Lower the setpoint slightly and turn down hold power.', res.total_energy_kJ, tgt.maxEnergy);
            end
            if passed
                notes{end+1} = sprintf('Nice job! You hit every target and saved %.1f%% energy compared to running without a thermostat (%.1f kJ vs %.1f kJ).', ...
                    savedPct, res.total_energy_kJ, resBase.total_energy_kJ);
            end

            out.passed    = passed;
            out.tableData = tableData;
            out.notes     = notes;
            out.savedPct  = savedPct;
    end
end

function s = pf(ok)
    if ok
        s = 'PASS';
    else
        s = 'FAIL';
    end
end
