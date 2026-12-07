function state = drawPopper(ax, action, data, state)
% Three-dimensional visual renderer. All motion is illustrative.
    if nargin < 2
        error('drawPopper:Inputs','Run DormPartyPopcornApp, not drawPopper directly.');
    end
    switch lower(action)
        case 'init'
            if nargin < 3 || isempty(data), data = 0; end
            state = initializePopper(ax, data);
        case 'update'
            state = updatePopper(data, state);
        otherwise
            error('drawPopper:InvalidAction', 'Use init or update.');
    end
end

function state = initializePopper(ax, theme)
    %% Set up the three-dimensional scene
    state = struct();
    cla(ax, 'reset');
    hold(ax, 'on');
    axis(ax, 'equal');
    xlim(ax, [-4.5 4.5]); ylim(ax, [-4.5 4.5]); zlim(ax, [-0.8 8.5]);
    view(ax, 0, 12);
    ax.Projection = 'orthographic';
    ax.Color = [0.97 0.98 0.99];
    axis(ax, 'off');
    grid(ax, 'off');
    ax.SortMethod = 'depth';

    %% Machine body and metallic heating plate
    drawRoom(ax, theme);
    disk(ax, 3.65, 0.01, [0.43 0.30 0.22]);
    % A radius profile produces rounded edges on the base.
    [X,Y,Z] = cylinder([2.85 3.12 3.25 3.25 3.10], 80);
    Z = 0.15 + 1.55*Z;
    surf(ax,X,Y,Z,'FaceColor',[0.76 0.06 0.10], ...
        'EdgeColor','none','FaceLighting','gouraud', ...
        'SpecularStrength',0.65);
    disk(ax,3.10,1.70,[0.18 0.19 0.21]);
    state.hPlate = disk(ax,2.88,1.76,[0.45 0.46 0.49]);
    for r = 0.6:0.55:2.8
        th = linspace(0,2*pi,100);
        plot3(ax,r*cos(th),r*sin(th),1.77+0*th, ...
            'Color',[0.32 0.33 0.35],'LineWidth',0.6);
    end
    % Handles on either side.
    [sx,sy,sz] = sphere(20);
    for side = [-1 1]
        surf(ax,side*3.35+0.72*sx,0.42*sy,1.18+0.20*sz, ...
            'FaceColor',[0.16 0.17 0.19],'EdgeColor','none');
    end
    %% Stirring mechanism
    state.hStir = plot3(ax,[-2.5 2.5],[0 0],[1.91 1.91], ...
        'Color',[0.68 0.70 0.73],'LineWidth',4);
    surf(ax,0.22*sx,0.22*sy,1.93+0.16*sz, ...
        'FaceColor',[0.28 0.29 0.31],'EdgeColor','none');

    %% Transparent dome and lid
    [theta,phi] = meshgrid(linspace(0,2*pi,81),linspace(0,pi/2,40));
    X = 3.08*cos(theta).*cos(phi);
    Y = 3.08*sin(theta).*cos(phi);
    Z = 1.78+4.05*sin(phi);
    state.hAir = surf(ax,X,Y,Z,'FaceColor',[0.83 0.93 1], ...
        'FaceAlpha',0.13,'EdgeColor','none','FaceLighting','gouraud', ...
        'SpecularStrength',0.85);
    th = linspace(0,2*pi,120);
    plot3(ax,3.08*cos(th),3.08*sin(th),1.79+0*th, ...
        'Color',[0.45 0.58 0.65],'LineWidth',1.5);
    [X,Y,Z] = cylinder([0.78 0.82 0.72],48);
    surf(ax,X,Y,5.76+0.32*Z,'FaceColor',[0.17 0.19 0.22], ...
        'EdgeColor','none');
    disk(ax,0.72,6.08,[0.23 0.25 0.28]);
    % Thin highlights suggest reflections on the glass.
    ph = linspace(0.18,1.30,40);
    for angle = [-2.25 -2.10]
        plot3(ax,3.10*cos(angle)*cos(ph),3.10*sin(angle)*cos(ph), ...
            1.78+4.06*sin(ph),'Color',[0.92 0.97 1], 'LineWidth',1.8);
    end

    %% Kernel geometry and repeatable random positions
    nK = 60;
    state.nK = nK;
    stream = RandStream('mt19937ar','Seed',42);
    state.radius = 2.48*sqrt(rand(stream,nK,1));
    state.angle = 2*pi*rand(stream,nK,1);
    state.phase = 2*pi*rand(stream,nK,1);
    [~,state.popOrder] = sort(rand(stream,nK,1));
    [~,state.burnOrder] = sort(rand(stream,nK,1));
    [state.sx,state.sy,state.sz] = sphere(8);
    state.hKernel = gobjects(nK,1);
    state.hFluff = gobjects(nK,3);
    % Three rounded lobes give each popped kernel an irregular shape.
    state.lobes = [-0.13 0 0.04; 0.11 0.08 0.10; 0 -0.09 0.19];
    for k = 1:nK
        x = state.radius(k)*cos(state.angle(k));
        y = state.radius(k)*sin(state.angle(k));
        state.hKernel(k) = surf(ax,x+0.13*state.sx,y+0.09*state.sy, ...
            1.90+0.09*state.sz,'FaceColor',[0.94 0.63 0.10], ...
            'EdgeColor','none','FaceLighting','gouraud');
        for j = 1:3
            state.hFluff(k,j) = surf(ax,state.sx,state.sy,state.sz, ...
                'FaceColor',[1 0.96 0.81],'EdgeColor','none', ...
                'FaceLighting','gouraud','Visible','off');
        end
    end
    state.wasPop = false(nK,1);
    state.popTime = zeros(nK,1);

    %% Fan window and recirculating airflow (illustrative)
    th = linspace(0,2*pi,60);
    plot3(ax, 2.35+0.43*cos(th), -2.35+0*th, 0.95+0.43*sin(th), 'Color',[0.25 0.65 0.9],'LineWidth',2);
    state.hFan = gobjects(4,1);
    for j=1:4
        state.hFan(j)=plot3(ax,NaN,NaN,NaN,'Color',[0.25 0.65 0.9],'LineWidth',4);
    end
    state.hFanTxt=text(ax,2.35,-2.5,0.35,'Fan OFF','Color','w','FontSize',8,'HorizontalAlignment','center');
    state.hFlow=gobjects(4,1);
    for j=1:4
        state.hFlow(j)=quiver3(ax,0,0,0,0,0,0,0,'Color',[0.1 0.65 0.95],'LineWidth',2,'Visible','off');
    end

    %% Heat waves and smoke
    state.waveZ = linspace(2.0,4.2,30);
    state.hWaves = gobjects(3,1);
    for w = 1:3
        state.hWaves(w) = plot3(ax,NaN,NaN,NaN,'Color',[0.95 0.55 0.22], ...
            'LineWidth',1.2,'Visible','off');
    end
    state.hSmoke = gobjects(5,1);
    for j = 1:5
        state.hSmoke(j) = surf(ax,state.sx,state.sy,state.sz,'FaceColor',[0.25 0.25 0.27], ...
            'EdgeColor','none','FaceAlpha',0.1,'Visible','off');
    end

    %% Front display and status readouts
    % The camera looks toward the front (negative Y).
    patch(ax,[-1.95 1.95 1.95 -1.95],[-3.29 -3.29 -3.29 -3.29], ...
        [0.42 0.42 1.32 1.32],[0.10 0.13 0.17],'EdgeColor','none');
    state.hLED = plot3(ax,-1.68,-3.34,1.12,'o','MarkerSize',7, ...
        'MarkerFaceColor',[0.5 0.5 0.5],'MarkerEdgeColor','w');
    state.hModeTxt = text(ax,-1.45,-3.35,1.12,'Thermostat: Ready', ...
        'Color','w','FontSize',8,'FontWeight','bold','Clipping','off');
    state.hPowTxt = text(ax,0,-3.35,0.72,'Heater: 0 W', ...
        'HorizontalAlignment','center','Color',[0.82 0.90 1],'FontSize',8);
    text(ax,0,0,6.32,'Closed Chamber (Constant Volume)', ...
        'HorizontalAlignment','center','FontSize',9,'FontWeight','bold', ...
        'BackgroundColor',[0.96 0.96 0.98],'Margin',1);
    state.hBanner = text(ax,0,0,7.55,'Ready - adjust settings and press Run', ...
        'HorizontalAlignment','center','FontSize',10,'FontWeight','bold', ...
        'Color',[0.15 0.25 0.35],'BackgroundColor',[0.91 0.94 0.98],'Margin',4);
    state.hLeft = text(ax,0,0,7.05,'T_{air}: 25.0 C | T_{kernel}: 25.0 C', ...
        'HorizontalAlignment','center','FontSize',9,'FontWeight','bold', ...
        'BackgroundColor',[0.96 0.96 0.98],'Margin',1);
    state.hRight = text(ax,0,0,6.72,'P: 101.3 kPa | Popped: 0%', ...
        'HorizontalAlignment','center','FontSize',9,'FontWeight','bold', ...
        'BackgroundColor',[0.96 0.96 0.98],'Margin',1);
    camlight(ax,'headlight');
    camlight(ax,-45,35);
    lighting(ax,'gouraud');
    hold(ax,'off');
end

function state = updatePopper(data,state)
    if isempty(state) || ~isfield(state,'hAir') || ~isgraphics(state.hAir)
        return;
    end
    %% Read the current frame
    t = data.t; Ta = data.T_air; Tk = data.T_kernel;
    Qin = data.Q_in; pop = data.popped_pct; burn = data.burnt_pct;
    S = 0;
    if isfield(data,'fanSpeed'), S = data.fanSpeed/100; end
    for j=1:4
        a = (j-1)*pi/2 + 12*S*t;
        state.hFan(j).XData = 2.35+[0.05 0.35]*cos(a);
        state.hFan(j).YData = [-2.5 -2.5];
        state.hFan(j).ZData = 0.95+[0.05 0.35]*sin(a);
        h = state.hFlow(j);
        h.XData = (j-2.5)*0.85; h.YData = -0.5;
        h.ZData = 2+mod(t*S+j*0.3,1.3);
        h.UData = 0; h.VData = 0; h.WData = 0.3+0.8*S;
        if S>0, h.Visible='on'; else, h.Visible='off'; end
    end
    state.hFanTxt.String = sprintf('Fan %.0f%%',100*S);
    hot = min(max((Ta-25)/185,0),1);
    glow = min(max(Qin/1000,0),1);
    state.hAir.FaceColor = (1-hot)*[0.83 0.93 1]+hot*[1 0.58 0.32];
    state.hAir.FaceAlpha = 0.13+0.10*hot;
    state.hPlate.FaceColor = (1-glow)*[0.45 0.46 0.49]+glow*[1 0.30 0.06];
    %% Stirring and kernel motion (visual only)
    angle = 1.8*t;
    state.hStir.XData = [-2.5 2.5]*cos(angle);
    state.hStir.YData = [-2.5 2.5]*sin(angle);
    nK = state.nK;
    nPop = min(nK,max(0,round(nK*pop/100)));
    nBurn = min(nK,max(0,round(nK*burn/100)));
    isPop = false(nK,1); isBurn = false(nK,1);
    isPop(state.popOrder(1:nPop)) = true;
    isBurn(state.burnOrder(1:nBurn)) = true;
    newlyPopped = isPop & ~state.wasPop;
    state.popTime(newlyPopped) = t;
    state.wasPop = isPop;
    for k = 1:nK
        a = state.angle(k)+0.45*t;
        r = state.radius(k);
        x = r*cos(a); y = r*sin(a);
        z = 1.90+(0.04+0.65*S)*abs(sin((4+4*S)*t+state.phase(k)));
        if isPop(k)
            % Brief jump when popping, followed by settling into the pile.
            age = max(0,t-state.popTime(k));
            jump = 0.9*abs(sin(6*age))*exp(-1.8*age);
            z = 2.05+0.65*(1-r/2.6)*pop/100+jump+0.65*S*abs(sin(5*t+state.phase(k)));
            state.hKernel(k).Visible = 'off';
            for j = 1:3
                h = state.hFluff(k,j);
                offset = state.lobes(j,:);
                h.XData = x+offset(1)+0.19*state.sx;
                h.YData = y+offset(2)+0.18*state.sy;
                h.ZData = z+offset(3)+0.17*state.sz;
                if isBurn(k)
                    h.FaceColor = [0.23 0.12 0.06];
                else
                    h.FaceColor = [1 0.97 0.84]-(j-1)*[0.025 0.035 0.05];
                end
                h.Visible = 'on';
            end
        else
            h = state.hKernel(k);
            h.XData = x+0.13*state.sx;
            h.YData = y+0.09*state.sy;
            h.ZData = z+0.09*state.sz;
            if isBurn(k)
                h.FaceColor = [0.25 0.13 0.05];
            else
                h.FaceColor = [0.94 0.63 0.10];
            end
            h.Visible = 'on';
            set(state.hFluff(k,:),'Visible','off');
        end
    end
    %% Heat waves and smoke
    for w = 1:3
        h = state.hWaves(w);
        if Ta > 65
            h.XData = (w-2)*1.3+0.13*sin(4*state.waveZ-5*t+w);
            h.YData = 0.5+0*state.waveZ;
            h.ZData = state.waveZ;
            h.Color = (1-hot)*[0.98 0.83 0.62]+hot*[0.93 0.30 0.10];
            h.Visible = 'on';
        else
            h.Visible = 'off';
        end
    end
    for j = 1:5
        h = state.hSmoke(j);
        if burn > 1
            height = 3.3+mod(0.45*t+0.35*j,1.65);
            radius = 0.23+0.06*j;
            h.XData = 0.45*sin(t+j)+radius*state.sx;
            h.YData = 0.35*cos(t+j)+radius*state.sy;
            h.ZData = height+radius*state.sz;
            h.FaceAlpha = min(0.42,0.05+0.004*burn);
            h.Visible = 'on';
        else
            h.Visible = 'off';
        end
    end
    %% Thermostat and status display
    if data.mode == 0
        state.hLED.MarkerFaceColor = [0.88 0.20 0.20];
        state.hModeTxt.String = 'Thermostat: OFF';
        state.hModeTxt.Color = [1 0.55 0.55];
        state.hPowTxt.String = sprintf('Heater: %.0f W (Constant)',Qin);
    elseif data.mode == 1
        state.hLED.MarkerFaceColor = [1 0.62 0.10];
        state.hModeTxt.String = 'Thermostat: Heating';
        state.hModeTxt.Color = [1 0.86 0.45];
        state.hPowTxt.String = sprintf('Heater: %.0f W | Target: %.0f C',Qin,data.T_set);
    else
        state.hLED.MarkerFaceColor = [0.18 0.85 0.42];
        state.hModeTxt.String = 'Thermostat: Holding';
        state.hModeTxt.Color = [0.55 1 0.72];
        state.hPowTxt.String = sprintf('Hold: %.0f W | Target: %.0f C',Qin,data.T_set);
    end
    state.hLeft.String = sprintf('T_{air}: %.1f C | T_{kernel}: %.1f C',Ta,Tk);
    state.hRight.String = sprintf('P: %.1f kPa | Popped: %.0f%%',data.P_kPa,pop);
    if Tk >= 210 || burn > 1
        state.hBanner.String = sprintf('WARNING: Burning! (%.1f%% burnt)',burn);
        state.hBanner.Color = [1 1 1];
        state.hBanner.BackgroundColor = [0.82 0.15 0.15];
    elseif Tk >= 180 && Tk <= 200
        state.hBanner.String = sprintf('Ideal Popping Zone (t = %.0f s | %.0f%% popped)',t,pop);
        state.hBanner.Color = [0.06 0.36 0.18];
        state.hBanner.BackgroundColor = [0.84 0.96 0.88];
    else
        state.hBanner.String = sprintf('Heating Up (t = %.0f s | Q_in = %.0f W)',t,Qin);
        state.hBanner.Color = [0.16 0.26 0.42];
        state.hBanner.BackgroundColor = [0.90 0.94 0.99];
    end
end

function h = disk(ax,r,z,color)
% Draw a filled horizontal circular surface.
    theta = linspace(0,2*pi,100);
    h = patch(ax,r*cos(theta),r*sin(theta),z+0*theta,color, ...
        'EdgeColor','none','FaceLighting','gouraud');
end


function drawRoom(ax, theme)
% Decorative scenery only; no effect on the thermodynamic model.
    walls = [0.94 0.95 0.97; 0.23 0.19 0.36; 0.23 0.37 0.42; 0.32 0.22 0.43; 0.24 0.40 0.57];
    bars = [0.3 0.4 0.5; 0.49 0.30 0.70; 0.18 0.52 0.57; 0.85 0.37 0.15; 0.20 0.52 0.73];
    names = {'Free Play','Dorm Movie Night','Late-Night Study Snack','Big Batch for Game Night','Chilly Balcony Party'};
    k = max(1,min(5,round(theme)+1));
    ax.Color = walls(k,:);
    % Back wall is behind the machine (positive Y).
    wallRect(ax,-4.5,4.5,-0.5,8.5,4.4,walls(k,:));
    % Wooden tabletop and front apron.
    patch(ax,[-4.5 4.5 4.5 -4.5],[-4.5 -4.5 4.5 4.5],[-.02 -.02 -.02 -.02],[.76 .49 .27],'EdgeColor','none','FaceLighting','none');
    wallRect(ax,-4.5,4.5,-.65,-.02,-4.5,[.48 .27 .13]);
    for x=-4:1:4
        plot3(ax,[x x],[-4.5 4.5],[0 0],'Color',[.60 .37 .19],'LineWidth',.7);
    end
    switch theme
        case 1
            % Wall-mounted TV with a dark screen and Netflix-style N.
            wallRect(ax,-4.2,-1.2,3.3,5.15,4.3,[.10 .10 .14]);
            wallRect(ax,-4.10,-1.30,3.40,5.05,4.25,[.035 .035 .055]);
            text(ax,-2.7,4.18,4.22,'N','Color',[.90 .03 .06], ...
                'FontSize',26,'FontWeight','bold','HorizontalAlignment','center');
            % TV stand and wooden shelf.
            wallRect(ax,-2.85,-2.55,3.05,3.30,4.24,[.12 .12 .15]);
            wallRect(ax,-3.35,-2.05,2.96,3.06,4.22,[.12 .12 .15]);
            wallRect(ax,-4.3,-1.1,2.76,2.94,4.18,[.76 .49 .27]);
            x=linspace(-4.2,4.2,13); z=7.8-.55*sin(linspace(0,pi,13));
            plot3(ax,x,4.2+0*x,z,'Color',[.12 .10 .16]);
            scatter3(ax,x,4.1+0*x,z,35,[1 .83 .35],'filled');
        case 2
            for j=1:5
                wallRect(ax,-4.2,-2.0,1.0+.34*j,1.28+.34*j,4.2,[.25+.10*j .65-.06*j .45]);
            end
            plot3(ax,[3.8 3.8 2.8],[4.1 4.1 4.1],[.3 4.8 5.6],'Color',[.85 .76 .49],'LineWidth',5);
            wallRect(ax,2.1,3.4,4.8,5.6,4.0,[1 .83 .39]);
        case 3
            wallRect(ax,-4.2,-1.5,3.0,5.8,4.3,[.12 .14 .23]);
            text(ax,-2.85,4.2,4.4,'GAME ON','Color',[.35 1 .82],'FontWeight','bold','HorizontalAlignment','center');
            for j=1:24
                x=-4.2+mod(j*1.73,8.4); z=2+mod(j*1.37,5.5);
                colors=[1 .55 .3; .35 .85 .95; .9 .5 .9];
                scatter3(ax,x,4.1,z,18,colors(mod(j,3)+1,:),'filled');
            end
        case 4
            for j=1:7
                x=-4.4+(j-1)*1.3;
                wallRect(ax,x,x+.8,.1,1.5+mod(j*1.3,2),4.3,[.13 .23 .37]);
            end
            for j=1:35
                x=-4.3+mod(j*1.73,8.6); z=2+mod(j*1.37,5.8);
                scatter3(ax,x,4.1,z,12,[.91 .97 1],'filled');
            end
            plot3(ax,[-4.5 4.5],[3.9 3.9],[2.1 2.1],'Color',[.65 .77 .86],'LineWidth',4);
    end
    text(ax,0,0,8.15,names{k},'HorizontalAlignment','center','FontWeight','bold','FontSize',12,'Color','w','BackgroundColor',bars(k,:),'Margin',5);
end

function wallRect(ax,x1,x2,z1,z2,y,col)
    patch(ax,[x1 x2 x2 x1],y*ones(1,4),[z1 z1 z2 z2],col,'EdgeColor','none','FaceLighting','none');
end
