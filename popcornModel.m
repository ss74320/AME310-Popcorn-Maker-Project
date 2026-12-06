function res = popcornModel(params)
% POPCORNMODEL Simulate the virtual closed-chamber popcorn maker.
% Usage: res = popcornModel() or res = popcornModel(params)
% params is a structure containing optional parameter overrides.
% Temperatures are in Celsius except in ideal-gas calculations.
% T_air represents the combined air and plate thermal node.

    %% 1. Load settings
    p = defaultParameters();
    if nargin >= 1 && isstruct(params)
        names = fieldnames(params);
        for i = 1:numel(names)
            name = names{i};
            p.(name) = params.(name);
        end
    end

    % Fan speed is a percentage; constant throughout a trial.
    validateattributes(p.fanSpeed, {'numeric'}, {'scalar','real','finite','>=',0,'<=',100});
    S = double(p.fanOn) * p.fanSpeed / 100;
    p.fanPower = p.fanMaxPower * S^3;

    %% 2. Calculate mass and thermal capacitances
    T0_K = p.T_init + 273.15;
    % Convert initial pressure from kPa to Pa before using PV = mRT.
    m_air = (p.P_init * 1000 * p.V_chamber) / (p.R_air * T0_K);
    % Thermal capacitance is the energy needed for a one-degree rise [J/K].
    C_air_plate = m_air * p.cv_air + p.m_plate * p.c_plate;
    C_kernel = p.m_kernel * p.c_kernel;
    % Assumed scaling of effective heat transfer with batch mass.
    hA_ak = p.hA_ref * (p.m_kernel / 0.10)^(2/3) * (1 + p.fanEnhancement*S);

    %% 3. Create time vector and preallocate result arrays
    dt = p.dt;
    N = max(2, round(p.t_end / dt) + 1);
    t = linspace(0, (N - 1) * dt, N)';
    T_air = zeros(N, 1);
    T_kernel = zeros(N, 1);
    P_kPa = zeros(N, 1);
    Q_in = zeros(N, 1);
    Q_loss = zeros(N, 1);
    Q_pop = zeros(N, 1);
    f_pop = zeros(N, 1);
    f_burn = zeros(N, 1);
    mode = zeros(N, 1); % 0 = off, 1 = high heat, 2 = holding
    E_in = zeros(N, 1);
    E_loss = zeros(N, 1);
    E_pop = zeros(N, 1);

    %% 4. Set initial conditions
    % State vector: temperatures, fractions, cumulative energies.
    % y(1): air/plate temperature; y(2): kernel temperature
    % y(3): popped fraction; y(4): burnt fraction
    % y(5): input energy; y(6): heat lost; y(7): popping energy
    y = [p.T_init; p.T_init; 0; 0; 0; 0; 0];
    holding = false;
    T_air(1) = y(1);
    T_kernel(1) = y(2);
    P_kPa(1) = p.P_init;
    Q_in(1) = p.Q_heater;
    Q_loss(1) = p.UA_loss * (y(1) - p.T_amb);
    if p.thermostatOn
        mode(1) = 1;
    end

    %% 5. Advance the simulation one time step at a time
    for i = 1:(N - 1)
        % Evaluate the controller once per step; keep power fixed during RK4.
        [Q_cmd, st, holding] = heaterControl(y(1), holding, p);
        y = rk4Step(y, dt, Q_cmd, C_air_plate, C_kernel, hA_ak, p);
        % Limit fractions to the physical interval [0, 1].
        y(3) = min(max(y(3), 0), 1);
        y(4) = min(max(y(4), 0), 1);

        % Store the new state at the next time index.
        T_air(i+1) = y(1);
        T_kernel(i+1) = y(2);
        f_pop(i+1) = y(3);
        f_burn(i+1) = y(4);
        E_in(i+1) = y(5);
        E_loss(i+1) = y(6);
        E_pop(i+1) = y(7);
        Q_in(i+1) = Q_cmd;
        mode(i+1) = st;
        Q_loss(i+1) = p.UA_loss * (y(1) - p.T_amb);
        Q_pop(i+1) = p.m_kernel * p.h_pop * popRate(y(2), y(3), p);
        % Ideal-gas pressure, converted from Pa to kPa.
        P_kPa(i+1) = (m_air * p.R_air * (y(1) + 273.15) / p.V_chamber) / 1000;
    end

    %% 6. Check energy conservation and calculate performance
    dU_air_plate = C_air_plate * (T_air - p.T_init);
    dU_kernel = C_kernel * (T_kernel - p.T_init);
    % Popping energy is modeled separately from sensible internal energy.
    residual_J = E_in - (dU_air_plate + dU_kernel + E_pop + E_loss);
    % Element-wise division; denominator floor avoids division by zero.
    energy_err = 100 * abs(residual_J) ./ max(E_in, 1);
    popped_pct = 100 * f_pop;
    burnt_pct = 100 * f_burn;
    % Find the first stored sample with at least 95 percent popped.
    idx95 = find(popped_pct >= 95, 1, 'first');
    if isempty(idx95)
        time_to_95 = NaN;
    else
        time_to_95 = t(idx95);
    end
    useful_J = max(dU_kernel(end), 0) + E_pop(end);
    eff_pct = 100 * useful_J / max(E_in(end), 1);

    %% 7. Return results using the original application field names
    res.params = p;
    res.t = t;
    res.T_air = T_air;
    res.T_kernel = T_kernel;
    res.P_kPa = P_kPa;
    res.Q_in = Q_in; % heater only
    res.W_fan = p.fanPower * ones(size(t));
    res.P_total = Q_in + res.W_fan;
    res.E_fan = p.fanPower * t;
    res.E_heater = E_in - res.E_fan;
    res.hA_effective = hA_ak;
    res.Q_loss = Q_loss;
    res.Q_pop = Q_pop;
    res.popped_pct = popped_pct;
    res.burnt_pct = burnt_pct;
    res.mode = mode;
    res.dU_air_plate = dU_air_plate;
    res.dU_kernel = dU_kernel;
    res.E_in = E_in;
    res.E_loss = E_loss;
    res.E_pop = E_pop;
    res.energy_err_pct = energy_err;
    res.max_err_pct = max(energy_err);
    res.final_popped = popped_pct(end);
    res.final_burnt = burnt_pct(end);
    res.peak_T_air = max(T_air);
    res.peak_T_kernel = max(T_kernel);
    res.peak_P = max(P_kPa);
    res.total_energy_kJ = E_in(end) / 1000;
    res.efficiency_pct = eff_pct;
    res.time_to_95 = time_to_95;
end

%% Local function: default simulation parameters
function p = defaultParameters()
    % Operating settings
    p.fanOn = false;
    p.fanSpeed = 60;       % percent
    p.fanMaxPower = 30;    % W, assumed electrical input at full speed
    p.fanEnhancement = 0.5; % assumed maximum conductance increase
    p.Q_heater = 850;      % W
    p.m_kernel = 0.10;     % kg
    p.T_amb = 25;          % C
    p.T_init = 25;         % C
    p.P_init = 101.325;    % kPa, absolute
    p.thermostatOn = true;
    p.T_set = 188;         % C
    p.Q_hold = 200;        % W
    p.T_band = 3;          % C, hysteresis band
    p.t_end = 240;         % s
    p.dt = 0.25;           % s
    % Physical and effective model parameters (original values retained).
    p.V_chamber = 0.00568; % m^3, approximate gas volume
    p.R_air = 287;      % J/(kg*K)
    p.cv_air = 717;        % J/(kg*K)
    p.m_plate = 0.22;      % kg
    p.c_plate = 900;       % J/(kg*K)
    p.c_kernel = 2000;     % J/(kg*K)
    p.hA_ref = 14.0;       % W/K at 0.10 kg kernels
    p.UA_loss = 1.15;      % W/K
    p.h_pop = 140000;      % J/kg, modeled popping energy
    p.T_pop_start = 174;   % C
    p.T_burn = 210;        % C
    p.k_pop = 0.14;        % 1/s
    p.k_burn = 0.035;      % 1/s
end

%% Local function: thermostat controller
function [Q_cmd, st, holding] = heaterControl(T_air, holding, p)
    if p.thermostatOn
        % Remember the previous mode within the hysteresis band.
        if ~holding && T_air >= p.T_set
            holding = true;
        elseif holding && T_air <= (p.T_set - p.T_band)
            holding = false;
        end
        if holding
            Q_cmd = p.Q_hold;
            st = 2;
        else
            Q_cmd = p.Q_heater;
            st = 1;
        end
    else
        Q_cmd = p.Q_heater;
        st = 0;
    end
end

%% Local function: fourth-order Runge-Kutta integration
function yNext = rk4Step(y, dt, Q_cmd, C1, C2, hA_ak, p)
    % Evaluate the slope at the start, two midpoints, and the end.
    k1 = getDerivatives(y, Q_cmd, C1, C2, hA_ak, p);
    k2 = getDerivatives(y + 0.5*dt*k1, Q_cmd, C1, C2, hA_ak, p);
    k3 = getDerivatives(y + 0.5*dt*k2, Q_cmd, C1, C2, hA_ak, p);
    k4 = getDerivatives(y + dt*k3, Q_cmd, C1, C2, hA_ak, p);
    % Weighted average of the four slopes.
    yNext = y + (dt / 6) * (k1 + 2*k2 + 2*k3 + k4);
end

%% Local function: thermodynamic differential equations
function dydt = getDerivatives(y, Q_in, C1, C2, hA_ak, p)
    Ta = y(1);
    Tk = y(2);
    fp = min(max(y(3), 0), 1);
    fb = min(max(y(4), 0), 1);
    Q_loss = p.UA_loss * (Ta - p.T_amb);
    Q_ak = hA_ak * (Ta - Tk);
    df_pop = popRate(Tk, fp, p);
    Q_pop = p.m_kernel * p.h_pop * df_pop;
    df_brn = burnRate(Tk, Ta, fb, p);
    % First law for each thermal node [K/s].
    dTa = (Q_in + p.fanPower - Q_ak - Q_loss) / C1;
    dTk = (Q_ak - Q_pop) / C2;
    % Energy derivatives are powers [J/s].
    dydt = [dTa; dTk; df_pop; df_brn; Q_in + p.fanPower; Q_loss; Q_pop];
end

%% Local function: empirical popping rate
function r = popRate(Tk, fp, p)
    if Tk <= (p.T_pop_start - 4) || fp >= 1
        r = 0;
        return;
    end
    % Smooth temperature activation multiplied by remaining unpopped fraction.
    act = 1 / (1 + exp(-0.45 * (Tk - (p.T_pop_start + 5))));
    r = p.k_pop * act * (1 - fp);
end

%% Local function: empirical burning rate
function r = burnRate(Tk, Ta, fb, p)
    if fb >= 1
        r = 0;
        return;
    end
    % Excess kernel and air/plate temperatures contribute to burning.
    drive = max(0, Tk - p.T_burn) + 0.35 * max(0, Ta - (p.T_burn + 15));
    if drive <= 0
        r = 0;
    else
        r = p.k_burn * (drive / (drive + 18)) * (1 - fb);
    end
end
