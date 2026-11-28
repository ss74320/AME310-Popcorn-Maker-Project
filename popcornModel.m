function res = popcornModel(params)
% popcornModel - Closed-transient thermal simulation of a popcorn maker
% Models air/plate temperature (T_air) and kernel temperature (T_kernel)
% inside a closed chamber, with an optional thermostat controller.
%
% Inputs (params struct, any field optional):
%   Q_heater     - Heater power [W] (default 850 W, Dash popcorn maker)
%   m_kernel     - Mass of popcorn kernels [kg] (default 0.10 kg)
%   T_amb        - Ambient room temperature [C] (default 25 C)
%   T_init       - Initial temperature [C] (default 25 C)
%   P_init       - Initial chamber pressure [kPa] (default 101.325 kPa)
%   thermostatOn - true/false for thermostat controller
%   T_set        - Thermostat target temperature [C] (default 188 C)
%   Q_hold       - Heater power when holding at setpoint [W] (default 200 W)
%   t_end        - Simulation length [s] (default 240 s)

    % Default values (based on Dash 6-qt 850 W popcorn maker)
    p.Q_heater     = 850;      % W
    p.m_kernel     = 0.10;     % kg
    p.T_amb        = 25;       % C
    p.T_init       = 25;       % C
    p.P_init       = 101.325;  % kPa
    p.thermostatOn = true;
    p.T_set        = 188;      % C
    p.Q_hold       = 200;      % W
    p.T_band       = 3;        % C hysteresis band
    p.t_end        = 240;      % s
    p.dt           = 0.25;     % s time step

    % Physical properties (closed rigid chamber, constant specific heats)
    p.V_chamber    = 0.00568;  % m^3 (~6 quarts)
    p.R_air        = 287.05;   % J/(kg*K)
    p.cv_air       = 718;      % J/(kg*K)
    p.m_oil        = 0.025;    % kg
    p.c_oil        = 1970;     % J/(kg*K)
    p.m_plate      = 0.22;     % kg (aluminum heating plate)
    p.c_plate      = 897;      % J/(kg*K)
    p.c_kernel     = 1650;     % J/(kg*K)
    p.hA_ref       = 14.0;     % W/K (air/oil to kernels at 0.10 kg)
    p.UA_loss      = 1.15;     % W/K (heat loss to room)
    p.h_pop        = 140000;   % J/kg (energy absorbed during popping)
    p.T_pop_start  = 174;      % C
    p.T_burn       = 210;      % C
    p.k_pop        = 0.14;     % 1/s
    p.k_burn       = 0.035;    % 1/s

    % Overwrite defaults with any user inputs
    if nargin >= 1 && isstruct(params)
        fn = fieldnames(params);
        for i = 1:numel(fn)
            p.(fn{i}) = params.(fn{i});
        end
    end

    % Air mass from ideal gas law (stays constant in closed system)
    T0_K  = p.T_init + 273.15;
    m_air = (p.P_init * 1000 * p.V_chamber) / (p.R_air * T0_K);

    % Thermal capacitances [J/K]
    C_air_plate = m_air * p.cv_air + p.m_oil * p.c_oil + p.m_plate * p.c_plate;
    C_kernel    = p.m_kernel * p.c_kernel;
    hA_ak       = p.hA_ref * (p.m_kernel / 0.10)^(2/3);

    % Time vector and arrays
    dt = p.dt;
    N  = max(2, round(p.t_end / dt) + 1);
    t  = linspace(0, (N - 1) * dt, N)';

    T_air    = zeros(N, 1);
    T_kernel = zeros(N, 1);
    P_kPa    = zeros(N, 1);
    Q_in     = zeros(N, 1);
    Q_loss   = zeros(N, 1);
    Q_pop    = zeros(N, 1);
    f_pop    = zeros(N, 1);
    f_burn   = zeros(N, 1);
    mode     = zeros(N, 1);  % 0 = thermostat off, 1 = high heat, 2 = holding

    E_in     = zeros(N, 1);
    E_loss   = zeros(N, 1);
    E_pop    = zeros(N, 1);

    % State vector: [T_air, T_kernel, f_pop, f_burn, E_in, E_loss, E_pop]
    y = [p.T_init; p.T_init; 0; 0; 0; 0; 0];
    holding = false;

    T_air(1)    = y(1);
    T_kernel(1) = y(2);
    P_kPa(1)    = p.P_init;
    Q_in(1)     = p.Q_heater;
    Q_loss(1)   = p.UA_loss * (y(1) - p.T_amb);
    if p.thermostatOn
        mode(1) = 1;
    end

    % Integrate with 4th-order Runge-Kutta (RK4)
    for i = 1:(N - 1)
        if p.thermostatOn
            if ~holding && y(1) >= p.T_set
                holding = true;
            elseif holding && y(1) <= (p.T_set - p.T_band)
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

        k1 = getDerivatives(y,               Q_cmd, C_air_plate, C_kernel, hA_ak, p);
        k2 = getDerivatives(y + 0.5*dt*k1,   Q_cmd, C_air_plate, C_kernel, hA_ak, p);
        k3 = getDerivatives(y + 0.5*dt*k2,   Q_cmd, C_air_plate, C_kernel, hA_ak, p);
        k4 = getDerivatives(y + dt*k3,       Q_cmd, C_air_plate, C_kernel, hA_ak, p);

        y = y + (dt / 6) * (k1 + 2*k2 + 2*k3 + k4);
        y(3) = min(max(y(3), 0), 1);
        y(4) = min(max(y(4), 0), 1);

        T_air(i+1)    = y(1);
        T_kernel(i+1) = y(2);
        f_pop(i+1)    = y(3);
        f_burn(i+1)   = y(4);
        E_in(i+1)     = y(5);
        E_loss(i+1)   = y(6);
        E_pop(i+1)    = y(7);
        Q_in(i+1)     = Q_cmd;
        mode(i+1)     = st;
        Q_loss(i+1)   = p.UA_loss * (y(1) - p.T_amb);
        Q_pop(i+1)    = p.m_kernel * p.h_pop * popRate(y(2), y(3), p);

        % Closed-system ideal gas pressure
        P_kPa(i+1) = (m_air * p.R_air * (y(1) + 273.15) / p.V_chamber) / 1000;
    end

    % First Law energy balance check: E_in = dU_air_plate + dU_kernel + E_pop + E_loss
    dU_air_plate = C_air_plate * (T_air - p.T_init);
    dU_kernel    = C_kernel * (T_kernel - p.T_init);
    residual_J   = E_in - (dU_air_plate + dU_kernel + E_pop + E_loss);
    energy_err   = 100 * abs(residual_J) ./ max(E_in, 1);

    popped_pct = 100 * f_pop;
    burnt_pct  = 100 * f_burn;

    idx95 = find(popped_pct >= 95, 1, 'first');
    if isempty(idx95)
        time_to_95 = NaN;
    else
        time_to_95 = t(idx95);
    end

    % Useful thermal efficiency (energy going into heating + popping kernels)
    useful_J = max(dU_kernel(end), 0) + E_pop(end);
    eff_pct  = 100 * useful_J / max(E_in(end), 1);

    % Pack results
    res.params         = p;
    res.t              = t;
    res.T_air          = T_air;
    res.T_kernel       = T_kernel;
    res.P_kPa          = P_kPa;
    res.Q_in           = Q_in;
    res.Q_loss         = Q_loss;
    res.Q_pop          = Q_pop;
    res.popped_pct     = popped_pct;
    res.burnt_pct      = burnt_pct;
    res.mode           = mode;

    res.dU_air_plate   = dU_air_plate;
    res.dU_kernel      = dU_kernel;
    res.E_in           = E_in;
    res.E_loss         = E_loss;
    res.E_pop          = E_pop;
    res.energy_err_pct = energy_err;
    res.max_err_pct    = max(energy_err);

    res.final_popped   = popped_pct(end);
    res.final_burnt    = burnt_pct(end);
    res.peak_T_air     = max(T_air);
    res.peak_T_kernel  = max(T_kernel);
    res.peak_P         = max(P_kPa);
    res.total_energy_kJ = E_in(end) / 1000;
    res.efficiency_pct = eff_pct;
    res.time_to_95     = time_to_95;
end

% --- Local helper functions ---

function dydt = getDerivatives(y, Q_in, C1, C2, hA_ak, p)
    Ta = y(1);
    Tk = y(2);
    fp = min(max(y(3), 0), 1);
    fb = min(max(y(4), 0), 1);

    Q_loss = p.UA_loss * (Ta - p.T_amb);
    Q_ak   = hA_ak * (Ta - Tk);
    df_pop = popRate(Tk, fp, p);
    Q_pop  = p.m_kernel * p.h_pop * df_pop;
    df_brn = burnRate(Tk, Ta, fb, p);

    dTa = (Q_in - Q_ak - Q_loss) / C1;
    dTk = (Q_ak - Q_pop) / C2;

    dydt = [dTa; dTk; df_pop; df_brn; Q_in; Q_loss; Q_pop];
end

function r = popRate(Tk, fp, p)
    if Tk <= (p.T_pop_start - 4) || fp >= 1
        r = 0;
        return;
    end
    act = 1 / (1 + exp(-0.45 * (Tk - (p.T_pop_start + 5))));
    r = p.k_pop * act * (1 - fp);
end

function r = burnRate(Tk, Ta, fb, p)
    if fb >= 1
        r = 0;
        return;
    end
    drive = max(0, Tk - p.T_burn) + 0.35 * max(0, Ta - (p.T_burn + 15));
    if drive <= 0
        r = 0;
    else
        r = p.k_burn * (drive / (drive + 18)) * (1 - fb);
    end
end
