classdef DormPartyPopcornApp < matlab.apps.AppBase
% DormPartyPopcornApp - Interactive MATLAB simulator and game for a
% closed-transient Dash popcorn maker with a thermostat upgrade.
%
% Run by typing: DormPartyPopcornApp
% Keep this file and the four supporting .m files in the same folder.
% Properties store UI handles and simulation state; methods create the UI
% and respond to user actions. The timer replays precomputed model results.

    properties (Access = public)
        UIFigure    matlab.ui.Figure
        TabGroup    matlab.ui.container.TabGroup
        TabMenu     matlab.ui.container.Tab
        TabGame     matlab.ui.container.Tab
        TabFree     matlab.ui.container.Tab
        TabCompare  matlab.ui.container.Tab
    end

    properties (Access = private)
        Challenges  = struct([])
        Completed   = logical([])
        CurIdx      = 1

        % Game tab state
        GameRes     = struct()
        GameAnim    = struct()
        GameTimer   = []
        GameFrame   = 1
        GamePaused  = false

        % Free-play tab state
        FreeRes     = struct()
        FreeAnim    = struct()
        FreeTimer   = []
        FreeFrame   = 1
        FreePaused  = false

        % Compare tab cases
        CaseA       = struct()
        CaseAName   = 'Without Thermostat (850 W)'
        CaseB       = struct()
        CaseBName   = 'With Thermostat (188 C / 200 W)'

        % Main menu widgets
        LblProgress matlab.ui.control.Label

        % Game tab widgets
        DdLevel     matlab.ui.control.DropDown
        TxtStory    matlab.ui.control.TextArea
        LblInfo     matlab.ui.control.Label
        SwGFan matlab.ui.control.Switch
        SldGFan matlab.ui.control.Slider
        SwFFan matlab.ui.control.Switch
        SldFFan matlab.ui.control.Slider
        SwGTherm    matlab.ui.control.Switch
        LblGPow     matlab.ui.control.Label
        SldGPow     matlab.ui.control.Slider
        LblGSet     matlab.ui.control.Label
        SldGSet     matlab.ui.control.Slider
        LblGHold    matlab.ui.control.Label
        SldGHold    matlab.ui.control.Slider
        DdSpeed     matlab.ui.control.DropDown
        BtnGPause   matlab.ui.control.Button
        AxGAnim     matlab.ui.control.UIAxes
        LblGStats   matlab.ui.control.Label
        TblGScore   matlab.ui.control.Table
        TxtGNotes   matlab.ui.control.TextArea
        AxGTemp     matlab.ui.control.UIAxes
        AxGPop      matlab.ui.control.UIAxes
        AxGEnergy   matlab.ui.control.UIAxes

        % Free-play tab widgets
        SwFTherm    matlab.ui.control.Switch
        LblFPow     matlab.ui.control.Label
        SldFPow     matlab.ui.control.Slider
        LblFMass    matlab.ui.control.Label
        SldFMass    matlab.ui.control.Slider
        LblFSet     matlab.ui.control.Label
        SldFSet     matlab.ui.control.Slider
        LblFHold    matlab.ui.control.Label
        SldFHold    matlab.ui.control.Slider
        LblFAmb     matlab.ui.control.Label
        SldFAmb     matlab.ui.control.Slider
        BtnFPause   matlab.ui.control.Button
        AxFAnim     matlab.ui.control.UIAxes
        LblFStats   matlab.ui.control.Label
        TxtFNotes   matlab.ui.control.TextArea
        AxFTemp     matlab.ui.control.UIAxes
        AxFPop      matlab.ui.control.UIAxes
        AxFEnergy   matlab.ui.control.UIAxes

        % Compare tab widgets
        LblCaseA    matlab.ui.control.Label
        LblCaseB    matlab.ui.control.Label
        TblCompare  matlab.ui.control.Table
        AxCTemp     matlab.ui.control.UIAxes
        AxCPop      matlab.ui.control.UIAxes
        AxCPow      matlab.ui.control.UIAxes
    end

    methods (Access = public)
        function app = DormPartyPopcornApp()
            % Constructor: build the interface, load starting data, and show the window.
            appDir = fileparts(mfilename('fullpath'));
            if ~isempty(appDir)
                addpath(appDir);
            end

            app.Challenges = dormChallenges('list');
            app.Completed  = false(1, numel(app.Challenges));

            buildUI(app);
            loadChallenge(app, 1);
            resetFreePlay(app);
            loadDefaultComparison(app);

            registerApp(app, app.UIFigure);
            app.UIFigure.Visible = 'on';

            if nargout == 0
                clear app;
            end
        end

        function delete(app)
            % Destructor: stop both playback timers before closing the window.
            stopTimer(app, 'game');
            stopTimer(app, 'free');
            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end
    end

    methods (Access = private)
        function buildUI(app)
            % Create the parent figure and tabs before adding individual controls.
            app.UIFigure = uifigure('Visible', 'off');
            app.UIFigure.Name = 'Dorm Party Popcorn Maker - Thermodynamics Simulator';
            app.UIFigure.Position = [80 50 1320 800];
            app.UIFigure.Color = [0.96 0.97 0.98];
            app.UIFigure.CloseRequestFcn = @(~,~) delete(app);

            g = uigridlayout(app.UIFigure, [1 1]);
            g.Padding = [6 6 6 6];

            app.TabGroup   = uitabgroup(g);
            app.TabMenu    = uitab(app.TabGroup, 'Title', 'Main Menu');
            app.TabGame    = uitab(app.TabGroup, 'Title', 'Dorm Party Game');
            app.TabFree    = uitab(app.TabGroup, 'Title', 'Free Play');
            app.TabCompare = uitab(app.TabGroup, 'Title', 'Compare Cases');

            buildMenuTab(app);
            buildGameTab(app);
            buildFreeTab(app);
            buildCompareTab(app);
        end

        % ======================== MAIN MENU TAB ========================
        function buildMenuTab(app)
            g = uigridlayout(app.TabMenu, [3 3]);
            g.RowHeight = {135, 48, '1x'};
            g.ColumnWidth = {'1x', '1x', '1x'};
            g.Padding = [28 24 28 24];
            g.RowSpacing = 18;
            g.ColumnSpacing = 18;
            g.BackgroundColor = [0.95 0.96 0.98];
            app.TabMenu.BackgroundColor = [0.95 0.96 0.98];

            % Title banner (warm cream background with dark high-contrast text)
            bannerBg = [0.99 0.95 0.86];
            topP = uipanel(g, 'BackgroundColor', bannerBg, 'BorderType', 'line');
            topP.Layout.Row = 1;
            topP.Layout.Column = [1 3];
            tg = uigridlayout(topP, [3 1]);
            tg.RowHeight = {44, 28, 30};
            tg.Padding = [24 14 24 12];
            tg.BackgroundColor = bannerBg;

            uilabel(tg, 'Text', 'Dorm Party Popcorn Maker', ...
                'FontSize', 24, 'FontWeight', 'bold', 'FontColor', [0.64 0.12 0.16]);
            uilabel(tg, 'Text', 'Closed-Transient Thermodynamics Simulator with Thermostat Control', ...
                'FontSize', 13, 'FontWeight', 'bold', 'FontColor', [0.16 0.22 0.30]);
            uilabel(tg, 'Text', 'Tracks chamber air temperature, kernel temperature, closed-system pressure, popping yield, and energy use.', ...
                'FontSize', 11, 'FontColor', [0.28 0.33 0.40]);

            % Progress bar strip
            progP = uipanel(g, 'BackgroundColor', 'w');
            progP.Layout.Row = 2;
            progP.Layout.Column = [1 3];
            pg = uigridlayout(progP, [1 1]);
            pg.Padding = [16 8 16 8];
            pg.BackgroundColor = 'w';
            app.LblProgress = uilabel(pg, ...
                'Text', 'Dorm Party Challenges Completed: 0 / 4', ...
                'FontSize', 13, 'FontWeight', 'bold', 'FontColor', [0.18 0.24 0.32]);

            % Three mode cards
            makeMenuCard(app, g, 1, 'Dorm Party Game', [0.80 0.34 0.12], ...
                {'Play through 4 dorm party popcorn challenges:', ...
                 '- Movie night rescue (turn on the thermostat!)', ...
                 '- Late-night study snack on an energy budget', ...
                 '- Big batch for game night with friends', ...
                 '- Cold balcony party with extra heat loss'}, ...
                'Play Dorm Party Game', @(~,~) openTab(app, app.TabGame));

            makeMenuCard(app, g, 2, 'Free Play', [0.16 0.45 0.72], ...
                {'Experiment freely with the popcorn maker:', ...
                 '- Adjust heater power, kernel mass, and room temp', ...
                 '- Toggle the thermostat ON/OFF and tune setpoint', ...
                 '- Watch air vs. kernel temperature and pressure live', ...
                 '- Save runs as Case A or Case B to compare'}, ...
                'Open Free Play', @(~,~) openTab(app, app.TabFree));

            makeMenuCard(app, g, 3, 'Compare Cases', [0.14 0.54 0.32], ...
                {'Compare two operating setups side-by-side:', ...
                 '- See stock 850 W popper (thermostat OFF) vs. ON', ...
                 '- Compare peak air & kernel temperatures', ...
                 '- Compare burnt %, popped %, pressure, and energy (kJ)', ...
                 '- Test any two saved runs from Free Play'}, ...
                'Open Comparison', @(~,~) openTab(app, app.TabCompare));
        end

        function makeMenuCard(~, parentG, col, titleStr, color, lines, btnTxt, cb)
            p = uipanel(parentG, 'BackgroundColor', color, 'BorderType', 'none');
            p.Layout.Row = 3;
            p.Layout.Column = col;
            frame = uigridlayout(p, [1 1]);
            frame.Padding = [5 5 5 5];
            frame.BackgroundColor = color;
            inner = uipanel(frame, 'BorderType', 'none', 'BackgroundColor', 'w');
            cg = uigridlayout(inner, [4 1]);
            cg.RowHeight = {38, 112, '1x', 48};
            cg.BackgroundColor = 0.94*[1 1 1] + 0.06*color;
            cg.Padding = [16 14 16 14];
            cg.RowSpacing = 10;

            uilabel(cg, 'Text', titleStr, 'FontSize', 19, 'FontWeight', 'bold', 'FontColor', color, 'HorizontalAlignment', 'center');
            uitextarea(cg, 'Editable', 'off', 'Value', lines, 'FontSize', 12, ...
                'BackgroundColor', [0.98 0.99 1.0]);
            % HTML preview animates only while the pointer is inside it.
            preview = uihtml(cg);
            html = [ ...
                '<!doctype html><html><head><meta charset="utf-8"><style>html,body{margin:0;width:100%;height:100%;overflow:hidden;background:transparent}canvas{width:100%;height:100%;display:block}</style></head><body><canvas id="c"></canvas><script>' ...
                'const c=document.getElementById(''c''),g=c.getContext(''2d'');let t=0,active=false,last=null,raf=0;const kind=MODE;' ...
                'function box(x,y,w,h,r,col){g.fillStyle=col;g.beginPath();g.moveTo(x+r,y);g.arcTo(x+w,y,x+w,y+h,r);g.arcTo(x+w,y+h,x,y+h,r);g.arcTo(x,y+h,x,y,r);g.arcTo(x,y,x+w,y,r);g.fill()}' ...
                'function oval(x,y,a,b,col){g.fillStyle=col;g.beginPath();g.ellipse(x,y,a,b,0,0,Math.PI*2);g.fill()}' ...
                'function text(s,x,y,n,col){g.font=''bold ''+n+''px Arial'';g.textAlign=''center'';g.fillStyle=col;g.fillText(s,x,y)}' ...
                'function corn(x,y,s,p){g.save();g.translate(x,y);g.scale(s,s);if(!p){oval(0,0,5,7,''#dc9829'');oval(-1,-2,3,4,''#ffce57'')}else{oval(0,2,9,7,''#e2b86a'');for(let j=0;j<4;j++)oval(5*Math.cos(j*1.57),5*Math.sin(j*1.57),6,6,''#fff2ce'');oval(-2,-3,5,5,''#fffaf0'')}g.restore()}' ...
                'function machine(){g.save();g.translate(200,kind===1?147:135);g.scale(1.15,1.15);oval(0,91,110,10,''#d6dce0'');box(-105,38,210,47,13,''#a52b35'');box(-103,34,206,43,12,''#df4848'');box(-123,35,26,13,5,''#424a55'');box(97,35,26,13,5,''#424a55'');oval(0,35,98,13,''#4b5057'');g.save();g.beginPath();g.moveTo(-96,35);g.bezierCurveTo(-96,-103,96,-103,96,35);g.closePath();g.clip();g.fillStyle=''#e0f3fa'';g.fillRect(-100,-100,200,140);for(let j=0;j<30;j++){let x=(j*47%170)-85;let p=kind===1||t>0&&((t*.24+j*.071)%1)>.35;let y=28-(j*13%14)-(p?Math.max(0,Math.sin(t*5+j))* (12+j%4*10):0);corn(x,y,.65+j%3*.13,p)}g.restore();g.beginPath();g.moveTo(-96,35);g.bezierCurveTo(-96,-103,96,-103,96,35);g.strokeStyle=''#739bae'';g.lineWidth=3;g.stroke();g.beginPath();g.moveTo(-76,-3);g.quadraticCurveTo(-70,-43,-40,-54);g.strokeStyle=''#ffffff'';g.lineWidth=8;g.lineCap=''round'';g.stroke();box(-24,-74,48,12,5,''#39424e'');box(-44,47,88,23,6,''#303943'');oval(-32,58,4,4,''#76e4a1'');text(''188 C'',9,62,12,''#fff'');g.restore()}' ...
                'function charts(){const names=[''Temperature'',''Pressure'',''Popping'',''Energy''];for(let k=0;k<4;k++){let x=12+(k%2)*194,y=12+Math.floor(k/2)*119;box(x,y,182,108,10,''#fff'');text(names[k],x+91,y+18,13,''#36594b'');g.strokeStyle=''#dce9e1'';g.lineWidth=1;for(let j=0;j<4;j++){g.beginPath();g.moveTo(x+20,y+35+j*17);g.lineTo(x+167,y+35+j*17);g.stroke()}g.strokeStyle=''#8ba69a'';g.beginPath();g.moveTo(x+20,y+30);g.lineTo(x+20,y+90);g.lineTo(x+167,y+90);g.stroke();let progress=t===0?1:Math.min(1,(t%4)/3);for(let a=0;a<2;a++){g.strokeStyle=a?''#299b70'':''#e7833e'';g.lineWidth=3;g.beginPath();for(let j=0;j<=Math.floor(progress*70);j++){let u=j/70,v=k===2?1/(1+Math.exp(-12*(u-(a?.58:.4)))):k===3?u*(a?.6:.95):a?.65*(1-Math.exp(-5*u)):.95*u;let X=x+20+147*u,Y=y+90-58*v;if(j===0)g.moveTo(X,Y);else g.lineTo(X,Y)}g.stroke()}}text(''OFF'',155,260,11,''#e7833e'');text(''ON'',245,260,11,''#299b70'')}' ...
                'const themes=[[''#252844'',''#7956bd'',''#e6d2ff''],[''#243e52'',''#347e9c'',''#ffe2a0''],[''#fff0d9'',''#d97724'',''#a95216''],[''#dceffa'',''#438dbb'',''#ffffff'']];function decor(i){let a=themes[i][2];for(let j=0;j<24;j++){let x=12+j*47%376,y=55+j*31%180;if(i===0){text(''\u2726'',x,y,10+j%3*4,a)}else if(i===2){g.save();g.translate(x,y);g.rotate(j*.8);box(-2,-5,4,10,1,[''#e76c55'',''#4c9b8a'',''#e9b33c'',''#8d6cc4''][j%4]);g.restore()}else if(i===3){text(''\u2744'',x,55+(j*31+t*12)%180,12,a)}}if(i===1){for(let j=0;j<3;j++)box(18+j*3,215-j*12,53,10,2,[''#d6a85c'',''#6db6b1'',''#c87d86''][j]);g.strokeStyle=a;g.lineWidth=4;g.beginPath();g.moveTo(365,224);g.lineTo(365,125);g.lineTo(345,95);g.stroke();box(325,85,42,18,5,a)}}' ...
                'function draw(){let w=c.clientWidth,h=c.clientHeight;if(!w||!h)return;let d=window.devicePixelRatio||1;c.width=Math.round(w*d);c.height=Math.round(h*d);g.setTransform(d,0,0,d,0,0);let s=Math.min(w/400,h/270);g.translate((w-400*s)/2,(h-270*s)/2);g.scale(s,s);let i=Math.floor(t/2)%4;box(0,0,400,270,16,kind===1?themes[i][0]:kind===2?''#eaf5ff'':''#eaf7ef'');if(kind===3)charts();else{if(kind===1)decor(i);machine();if(kind===1){box(15,10,370,36,9,themes[i][1]);text([''Dorm Movie Night'',''Late-Night Study Snack'',''Game Night with Friends'',''Chilly Balcony Party''][i],200,33,17,''#fff'');for(let j=0;j<4;j++){g.globalAlpha=j===i?1:.35;oval(176+j*16,255,4,4,themes[i][2]);g.globalAlpha=1}}else{text(''POP!  POP!  POP!'',200,25,15,''#3978a6'')}}}' ...
                'function frame(now){if(!active)return;if(last!==null)t+=Math.min(.05,(now-last)/1000);last=now;draw();raf=requestAnimationFrame(frame)}function stop(){active=false;cancelAnimationFrame(raf);last=null}c.addEventListener(''mouseenter'',()=>{if(!active){active=true;last=null;raf=requestAnimationFrame(frame)}});c.addEventListener(''mouseleave'',stop);window.addEventListener(''blur'',stop);window.addEventListener(''resize'',draw);if(window.ResizeObserver)new ResizeObserver(draw).observe(c);draw();' ...
                '</script></body></html>' ...
            ];
            preview.HTMLSource = strrep(html, 'MODE', num2str(col));
            uibutton(cg, 'push', 'Text', btnTxt, 'FontSize', 13, 'FontWeight', 'bold', ...
                'BackgroundColor', color, 'FontColor', 'w', 'ButtonPushedFcn', cb);
        end

        % ======================== DORM PARTY GAME TAB ========================
        function buildGameTab(app)
            g = uigridlayout(app.TabGame, [1 3]);
            g.ColumnWidth = {315, 420, '1x'};
            g.Padding = [10 10 10 10];
            g.ColumnSpacing = 10;

            % Left: Challenge + Controls
            leftP = uipanel(g, 'Title', 'Challenge & Controls', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.97 0.98 0.99]);
            lg = uigridlayout(leftP, [18 2]);
            lg.Scrollable = 'on';
            lg.ColumnWidth = {'1x', '1x'};
            lg.RowHeight = {22, 28, 86, 30, 26, 28, 20, 42, 20, 42, 20, 42, 34, 34, 34, 28, 20, 42};
            lg.Padding = [10 8 10 8];
            lg.RowSpacing = 4;

            lbl = uilabel(lg, 'Text', 'Choose a Dorm Party Challenge:', 'FontWeight', 'bold');
            lbl.Layout.Row = 1;
            lbl.Layout.Column = [1 2];

            % Build the dropdown labels using a simple loop.
            names = cell(1, numel(app.Challenges));
            for i = 1:numel(app.Challenges)
                names{i} = app.Challenges(i).name;
            end
            app.DdLevel = uidropdown(lg, 'Items', names, 'ItemsData', 1:numel(app.Challenges), ...
                'Value', 1, 'ValueChangedFcn', @(s,~) loadChallenge(app, s.Value));
            app.DdLevel.Layout.Row = 2;
            app.DdLevel.Layout.Column = [1 2];

            app.TxtStory = uitextarea(lg, 'Editable', 'off', 'FontSize', 11, ...
                'BackgroundColor', [1.00 0.98 0.93]);
            app.TxtStory.Layout.Row = 3;
            app.TxtStory.Layout.Column = [1 2];

            app.LblInfo = uilabel(lg, 'Text', '', 'FontSize', 10.5, 'FontWeight', 'bold', ...
                'FontColor', [0.22 0.30 0.42]);
            app.LblInfo.Layout.Row = 4;
            app.LblInfo.Layout.Column = [1 2];

            lTh = uilabel(lg, 'Text', 'Thermostat Switch:', 'FontWeight', 'bold', 'FontColor', [0.08 0.45 0.24]);
            lTh.Layout.Row = 5; lTh.Layout.Column = 1;
            app.SwGTherm = uiswitch(lg, 'slider', 'Items', {'OFF', 'ON'}, 'Value', 'OFF', ...
                'ValueChangedFcn', @(~,~) updateGameThermState(app));
            app.SwGTherm.Layout.Row = 5;
            app.SwGTherm.Layout.Column = 2;

            lSp = uilabel(lg, 'Text', 'Animation Speed:', 'FontWeight', 'bold');
            lSp.Layout.Row = 6; lSp.Layout.Column = 1;
            app.DdSpeed = uidropdown(lg, 'Items', {'2x', '5x', '10x'}, 'ItemsData', [2 5 10], 'Value', 5);
            app.DdSpeed.Layout.Row = 6;
            app.DdSpeed.Layout.Column = 2;

            [app.LblGPow,  app.SldGPow]  = addSlider(app, lg, 7,  'Heater Power: %.0f W', [400 1200], 850);
            [app.LblGSet,  app.SldGSet]  = addSlider(app, lg, 9,  'Thermostat Setpoint: %.0f C', [170 220], 188);
            [app.LblGHold, app.SldGHold] = addSlider(app, lg, 11, 'Hold Power: %.0f W', [50 450], 200);

            bRun = uibutton(lg, 'push', 'Text', 'Run Live', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.14 0.56 0.32], 'FontColor', 'w', ...
                'ButtonPushedFcn', @(~,~) runGameSim(app, false));
            bRun.Layout.Row = 13; bRun.Layout.Column = 1;

            app.BtnGPause = uibutton(lg, 'push', 'Text', 'Pause', 'FontWeight', 'bold', 'Enable', 'off', ...
                'ButtonPushedFcn', @(~,~) toggleGamePause(app));
            app.BtnGPause.Layout.Row = 13;
            app.BtnGPause.Layout.Column = 2;

            bFast = uibutton(lg, 'push', 'Text', 'Instant Result', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.18 0.44 0.72], 'FontColor', 'w', ...
                'ButtonPushedFcn', @(~,~) runGameSim(app, true));
            bFast.Layout.Row = 14; bFast.Layout.Column = 1;

            bRst = uibutton(lg, 'push', 'Text', 'Reset', 'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(~,~) loadChallenge(app, app.CurIdx));
            bRst.Layout.Row = 14; bRst.Layout.Column = 2;

            bHint = uibutton(lg, 'push', 'Text', 'Show Hint', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.96 0.88 0.65], ...
                'ButtonPushedFcn', @(~,~) uialert(app.UIFigure, app.Challenges(app.CurIdx).hint, 'Hint', 'Icon', 'info'));
            bHint.Layout.Row = 15; bHint.Layout.Column = 1;

            bCmp = uibutton(lg, 'push', 'Text', 'Compare vs. Baseline', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.42 0.26 0.62], 'FontColor', 'w', ...
                'ButtonPushedFcn', @(~,~) sendGameToCompare(app));
            bCmp.Layout.Row = 15; bCmp.Layout.Column = 2;

            fanLabel = uilabel(lg, 'Text', 'Air Circulation:', 'FontWeight', 'bold');
            fanLabel.Layout.Row = 16; fanLabel.Layout.Column = 1;
            app.SwGFan = uiswitch(lg, 'slider', 'Items', {'OFF','ON'}, 'Value', 'OFF', ...
                'ValueChangedFcn', @(src,~) set(app.SldGFan,'Enable',pick(strcmp(src.Value,'ON'),'on','off')));
            app.SwGFan.Layout.Row = 16; app.SwGFan.Layout.Column = 2;
            [~, app.SldGFan] = addSlider(app, lg, 17, 'Fan Speed: %.0f %%', [0 100], 60);
            app.SldGFan.Enable = 'off';

            % Center: Animation + Scorecard
            midP = uipanel(g, 'Title', 'Popcorn Maker & Score', 'FontWeight', 'bold', 'BackgroundColor', 'w');
            mg = uigridlayout(midP, [4 1]);
            mg.RowHeight = {'1.25x', 42, 178, 96};
            mg.Padding = [8 6 8 6];
            mg.RowSpacing = 6;

            app.AxGAnim = uiaxes(mg);
            app.LblGStats = uilabel(mg, 'Text', 'Time: 0 s | T_air: 25.0 C | T_kernel: 25.0 C | P: 101.3 kPa', ...
                'FontName', 'Monospaced', 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'center', 'BackgroundColor', [0.92 0.95 0.98]);
            app.TblGScore = uitable(mg, 'ColumnName', {'Metric', 'Result', 'Target', 'Status'}, ...
                'ColumnWidth', {145, 92, 85, 60}, 'RowName', {});
            app.TxtGNotes = uitextarea(mg, 'Editable', 'off', 'FontSize', 11, ...
                'BackgroundColor', [0.97 0.98 1.0], ...
                'Value', {'Adjust the controls on the left and press Run Live or Instant Result.'});

            % Right: Live Plots
            rightP = uipanel(g, 'Title', 'Live Plots', 'FontWeight', 'bold', 'BackgroundColor', 'w');
            rg = uigridlayout(rightP, [3 1]);
            rg.RowHeight = {'1.15x', '1.05x', '0.85x'};
            rg.Padding = [6 6 6 6];
            app.AxGTemp   = uiaxes(rg);
            app.AxGPop    = uiaxes(rg);
            app.AxGEnergy = uiaxes(rg);
        end

        % ======================== FREE PLAY TAB ========================
        function buildFreeTab(app)
            g = uigridlayout(app.TabFree, [1 3]);
            g.ColumnWidth = {310, 410, '1x'};
            g.Padding = [10 10 10 10];
            g.ColumnSpacing = 10;

            leftP = uipanel(g, 'Title', 'Free-Play Controls', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.97 0.98 0.99]);
            lg = uigridlayout(leftP, [18 2]);
            lg.Scrollable = 'on';
            lg.ColumnWidth = {'1x', '1x'};
            lg.RowHeight = {28, 20, 42, 20, 42, 20, 42, 20, 42, 20, 42, 16, 34, 34, 34, 28, 20, 42};
            lg.Padding = [10 8 10 8];
            lg.RowSpacing = 4;

            lTh = uilabel(lg, 'Text', 'Thermostat Switch:', 'FontWeight', 'bold', 'FontColor', [0.08 0.45 0.24]);
            lTh.Layout.Row = 1; lTh.Layout.Column = 1;
            app.SwFTherm = uiswitch(lg, 'slider', 'Items', {'OFF', 'ON'}, 'Value', 'ON', ...
                'ValueChangedFcn', @(~,~) updateFreeThermState(app));
            app.SwFTherm.Layout.Row = 1;
            app.SwFTherm.Layout.Column = 2;

            [app.LblFPow,  app.SldFPow]  = addSlider(app, lg, 2,  'Heater Power: %.0f W', [400 1200], 850);
            [app.LblFMass, app.SldFMass] = addSlider(app, lg, 4,  'Kernel Mass: %.2f kg', [0.05 0.25], 0.10);
            [app.LblFSet,  app.SldFSet]  = addSlider(app, lg, 6,  'Thermostat Setpoint: %.0f C', [170 220], 188);
            [app.LblFHold, app.SldFHold] = addSlider(app, lg, 8,  'Hold Power: %.0f W', [50 450], 200);
            [app.LblFAmb,  app.SldFAmb]  = addSlider(app, lg, 10, 'Room Temperature: %.0f C', [5 40], 25);

            bRun = uibutton(lg, 'push', 'Text', 'Run Live', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.14 0.56 0.32], 'FontColor', 'w', ...
                'ButtonPushedFcn', @(~,~) runFreeSim(app, false));
            bRun.Layout.Row = 13; bRun.Layout.Column = 1;

            app.BtnFPause = uibutton(lg, 'push', 'Text', 'Pause', 'FontWeight', 'bold', 'Enable', 'off', ...
                'ButtonPushedFcn', @(~,~) toggleFreePause(app));
            app.BtnFPause.Layout.Row = 13;
            app.BtnFPause.Layout.Column = 2;

            bFast = uibutton(lg, 'push', 'Text', 'Instant Run', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.18 0.44 0.72], 'FontColor', 'w', ...
                'ButtonPushedFcn', @(~,~) runFreeSim(app, true));
            bFast.Layout.Row = 14; bFast.Layout.Column = 1;

            bRst = uibutton(lg, 'push', 'Text', 'Reset', 'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(~,~) resetFreePlay(app));
            bRst.Layout.Row = 14; bRst.Layout.Column = 2;

            bSaveA = uibutton(lg, 'push', 'Text', 'Save as Case A', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.85 0.24 0.22], 'FontColor', 'w', ...
                'ButtonPushedFcn', @(~,~) saveToCompare(app, 'A'));
            bSaveA.Layout.Row = 15; bSaveA.Layout.Column = 1;

            bSaveB = uibutton(lg, 'push', 'Text', 'Save as Case B', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.14 0.56 0.34], 'FontColor', 'w', ...
                'ButtonPushedFcn', @(~,~) saveToCompare(app, 'B'));
            bSaveB.Layout.Row = 15; bSaveB.Layout.Column = 2;

            fanLabel = uilabel(lg, 'Text', 'Air Circulation:', 'FontWeight', 'bold');
            fanLabel.Layout.Row = 16; fanLabel.Layout.Column = 1;
            app.SwFFan = uiswitch(lg, 'slider', 'Items', {'OFF','ON'}, 'Value', 'OFF', ...
                'ValueChangedFcn', @(src,~) set(app.SldFFan,'Enable',pick(strcmp(src.Value,'ON'),'on','off')));
            app.SwFFan.Layout.Row = 16; app.SwFFan.Layout.Column = 2;
            [~, app.SldFFan] = addSlider(app, lg, 17, 'Fan Speed: %.0f %%', [0 100], 60);
            app.SldFFan.Enable = 'off';

            midP = uipanel(g, 'Title', 'Popcorn Maker Animation', 'FontWeight', 'bold', 'BackgroundColor', 'w');
            mg = uigridlayout(midP, [3 1]);
            mg.RowHeight = {'1.4x', 46, 150};
            mg.Padding = [8 6 8 6];
            mg.RowSpacing = 6;

            app.AxFAnim = uiaxes(mg);
            app.LblFStats = uilabel(mg, 'Text', 'Ready in Free Play.', ...
                'FontName', 'Monospaced', 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'center', 'BackgroundColor', [0.92 0.95 0.98]);
            app.TxtFNotes = uitextarea(mg, 'Editable', 'off', 'FontSize', 11, ...
                'BackgroundColor', [0.98 0.98 0.99], 'Value', {'Run a simulation to see summary stats and warnings.'});

            rightP = uipanel(g, 'Title', 'Live Plots', 'FontWeight', 'bold', 'BackgroundColor', 'w');
            rg = uigridlayout(rightP, [3 1]);
            rg.RowHeight = {'1.15x', '1.05x', '0.85x'};
            rg.Padding = [6 6 6 6];
            app.AxFTemp   = uiaxes(rg);
            app.AxFPop    = uiaxes(rg);
            app.AxFEnergy = uiaxes(rg);
        end

        % ======================== COMPARE CASES TAB ========================
        function buildCompareTab(app)
            g = uigridlayout(app.TabCompare, [2 2]);
            g.RowHeight = {285, '1x'};
            g.ColumnWidth = {460, '1x'};
            g.Padding = [10 10 10 10];
            g.RowSpacing = 10;
            g.ColumnSpacing = 10;

            p1 = uipanel(g, 'Title', 'Case A vs. Case B Summary', 'FontWeight', 'bold', 'BackgroundColor', 'w');
            p1.Layout.Row = 1; p1.Layout.Column = 1;
            cg = uigridlayout(p1, [5 1]);
            cg.RowHeight = {34, 30, 22, 22, '1x'};
            cg.Padding = [8 6 8 6];
            cg.RowSpacing = 4;

            uibutton(cg, 'push', 'Text', 'Compare Stock Dash (850 W, OFF) vs. Thermostat (ON)', ...
                'FontWeight', 'bold', 'BackgroundColor', [0.14 0.54 0.34], 'FontColor', 'w', ...
                'ButtonPushedFcn', @(~,~) loadDefaultComparison(app));

            uibutton(cg, 'Text', 'Compare all four configurations (Free Play settings)', ...
                'ButtonPushedFcn', @(~,~) compareFour(app));
            app.LblCaseA = uilabel(cg, 'Text', 'Case A (Red):', 'FontWeight', 'bold', 'FontColor', [0.80 0.14 0.14]);
            app.LblCaseB = uilabel(cg, 'Text', 'Case B (Green):', 'FontWeight', 'bold', 'FontColor', [0.08 0.52 0.26]);

            app.TblCompare = uitable(cg, 'ColumnName', {'Metric', 'Case A', 'Case B', 'Difference'}, ...
                'ColumnWidth', {145, 90, 90, 110}, 'RowName', {});

            p2 = uipanel(g, 'Title', 'Temperature Comparison', 'FontWeight', 'bold', 'BackgroundColor', 'w');
            p2.Layout.Row = 1; p2.Layout.Column = 2;
            g2 = uigridlayout(p2, [1 1]);
            g2.Padding = [6 6 6 6];
            app.AxCTemp = uiaxes(g2);

            p3 = uipanel(g, 'Title', 'Popped vs. Burnt Comparison', 'FontWeight', 'bold', 'BackgroundColor', 'w');
            p3.Layout.Row = 2; p3.Layout.Column = 1;
            g3 = uigridlayout(p3, [1 1]);
            g3.Padding = [6 6 6 6];
            app.AxCPop = uiaxes(g3);

            p4 = uipanel(g, 'Title', 'Heater Power & Pressure', 'FontWeight', 'bold', 'BackgroundColor', 'w');
            p4.Layout.Row = 2; p4.Layout.Column = 2;
            g4 = uigridlayout(p4, [1 1]);
            g4.Padding = [6 6 6 6];
            app.AxCPow = uiaxes(g4);
        end

        function [lbl, sld] = addSlider(~, grid, startRow, fmt, lims, initVal)
            % Create a label and slider; callbacks refresh the label as the value changes.
            lbl = uilabel(grid, 'Text', sprintf(fmt, initVal), 'FontWeight', 'bold');
            lbl.Layout.Row = startRow;
            lbl.Layout.Column = [1 2];
            sld = uislider(grid, 'Limits', lims, 'Value', initVal, ...
                'ValueChangingFcn', @(~,e) set(lbl, 'Text', sprintf(fmt, e.Value)), ...
                'ValueChangedFcn',  @(~,e) set(lbl, 'Text', sprintf(fmt, e.Value)));
            sld.Layout.Row = startRow + 1;
            sld.Layout.Column = [1 2];
        end

        % ======================== CALLBACKS ========================
        function openTab(app, t)
            app.TabGroup.SelectedTab = t;
        end

        function loadChallenge(app, idx)
            stopTimer(app, 'game');
            app.CurIdx = idx;
            ch = app.Challenges(idx);

            app.TxtStory.Value = {ch.desc};
            app.LblInfo.Text   = sprintf('Batch: %.2f kg kernels  |  Room Temp: %d C', ch.m_kernel, ch.T_amb);

            app.SldGPow.Value  = ch.start.Q_heater;
            app.LblGPow.Text  = sprintf('Heater Power: %.0f W', ch.start.Q_heater);
            app.SldGSet.Value  = ch.start.T_set;
            app.LblGSet.Text  = sprintf('Thermostat Setpoint: %.0f C', ch.start.T_set);
            app.SldGHold.Value = ch.start.Q_hold;
            app.LblGHold.Text = sprintf('Hold Power: %.0f W', ch.start.Q_hold);
            app.SwGFan.Value = 'OFF'; app.SldGFan.Enable = 'off';
            app.SwGTherm.Value = pick(ch.start.thermostatOn, 'ON', 'OFF');
            updateGameThermState(app);

            tgt = ch.targets;
            app.TblGScore.Data = {
                'Popped Kernels',     '--', sprintf('>= %d %%', tgt.minPop),    '--';
                'Burnt Kernels',      '--', sprintf('<= %.1f %%', tgt.maxBurn), '--';
                'Time to 95% Popped', '--', sprintf('<= %d s', tgt.maxTime),    '--';
                'Energy Used',        '--', sprintf('<= %d kJ', tgt.maxEnergy), '--';
                'Peak Kernel Temp',   '--', sprintf('<= %d C', tgt.maxTemp),    '--';
                'Peak Pressure',      '--', sprintf('<= %d kPa', tgt.maxP),     '--';
                'Energy Balance Err', '--', '< 0.50 %',                         '--'
            };
            app.TxtGNotes.BackgroundColor = [0.97 0.98 1.0];
            app.TxtGNotes.Value = {'Adjust the thermostat and heater settings, then press Run Live or Instant Result.'};
            app.BtnGPause.Enable = 'off';
            app.BtnGPause.Text   = 'Pause';
            app.GamePaused       = false;

            app.GameAnim = drawPopper(app.AxGAnim, 'init', app.CurIdx);
            cla(app.AxGTemp);
            title(app.AxGTemp, 'Air & Kernel Temperature vs. Time');
            grid(app.AxGTemp, 'on');
            yyaxis(app.AxGPop, 'right');
            cla(app.AxGPop);
            yyaxis(app.AxGPop, 'left');
            cla(app.AxGPop);
            title(app.AxGPop, 'Popping Progress & Chamber Pressure');
            grid(app.AxGPop, 'on');
            cla(app.AxGEnergy);
            title(app.AxGEnergy, 'First Law Energy Balance');
            grid(app.AxGEnergy, 'on');
        end

        function updateGameThermState(app)
            isOn = strcmp(app.SwGTherm.Value, 'ON');
            en = pick(isOn, 'on', 'off');
            app.SldGSet.Enable  = en;
            app.SldGHold.Enable = en;
        end

        function p = getGameParams(app)
            ch = app.Challenges(app.CurIdx);
            p.Q_heater     = app.SldGPow.Value;
            p.m_kernel     = ch.m_kernel;
            p.T_amb        = ch.T_amb;
            p.T_init       = ch.T_amb;
            p.thermostatOn = strcmp(app.SwGTherm.Value, 'ON');
            p.T_set        = app.SldGSet.Value;
            p.Q_hold       = app.SldGHold.Value;
            p.fanOn = strcmp(app.SwGFan.Value, 'ON');
            p.fanSpeed = app.SldGFan.Value;
        end

        function runGameSim(app, instant)
            % Calculate the entire simulation first, then display it instantly or replay it.
            stopTimer(app, 'game');
            app.GameRes    = popcornModel(getGameParams(app));
            app.GameAnim   = drawPopper(app.AxGAnim, 'init', app.CurIdx);
            app.GamePaused = false;

            if instant
                app.GameFrame = numel(app.GameRes.t);
                drawGameFrame(app, app.GameFrame);
                finishGameRun(app);
                return;
            end

            app.GameFrame = 1;
            app.BtnGPause.Enable = 'on';
            app.BtnGPause.Text   = 'Pause';
            app.TxtGNotes.Value  = {'Running simulation...'};

            app.GameTimer = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.08, ...
                'TimerFcn', @(~,~) stepGame(app));
            start(app.GameTimer);
        end

        function stepGame(app)
            % Timer callback: advance the displayed frame unless playback is paused.
            if isempty(app.UIFigure) || ~isvalid(app.UIFigure)
                stopTimer(app, 'game');
                return;
            end
            if app.GamePaused
                return;
            end

            n = numel(app.GameRes.t);
            stride = max(1, round(app.DdSpeed.Value * 3));
            app.GameFrame = min(n, app.GameFrame + stride);
            drawGameFrame(app, app.GameFrame);

            if app.GameFrame >= n
                stopTimer(app, 'game');
                app.BtnGPause.Enable = 'off';
                finishGameRun(app);
            end
        end

        function drawGameFrame(app, k)
            r = app.GameRes;
            f = makeFrameData(app, r, k);
            app.GameAnim = drawPopper(app.AxGAnim, 'update', f, app.GameAnim);
            app.LblGStats.Text = sprintf('t: %3.0fs | T_air: %5.1fC | T_k: %5.1fC | P: %5.1fkPa | Pop: %4.1f%% | E: %5.1fkJ', ...
                r.t(k), r.T_air(k), r.T_kernel(k), r.P_kPa(k), r.popped_pct(k), r.E_in(k)/1000);
            plotResults('temp',   app.AxGTemp,   r, k);
            plotResults('pop',    app.AxGPop,    r, k);
            plotResults('energy', app.AxGEnergy, r, k);
        end

        function finishGameRun(app)
            % Grade the completed simulation and update the challenge progress.
            ch = app.Challenges(app.CurIdx);
            g  = dormChallenges('grade', app.GameRes, ch);
            app.TblGScore.Data = g.tableData;

            if g.passed
                app.Completed(app.CurIdx) = true;
                updateProgress(app);
                app.TxtGNotes.BackgroundColor = [0.90 0.98 0.92];
                app.TxtGNotes.Value = [{'CHALLENGE PASSED!'}, g.notes];
            else
                app.TxtGNotes.BackgroundColor = [1.00 0.93 0.93];
                app.TxtGNotes.Value = [{'Not quite yet - check the FAIL rows above:'}, g.notes];
            end
        end

        function toggleGamePause(app)
            if isempty(app.GameTimer) || ~isa(app.GameTimer, 'timer') || ~isvalid(app.GameTimer)
                return;
            end
            app.GamePaused = ~app.GamePaused;
            app.BtnGPause.Text = pick(app.GamePaused, 'Resume', 'Pause');
        end

        function updateProgress(app)
            done = sum(app.Completed);
            tot  = numel(app.Challenges);
            app.LblProgress.Text = sprintf('Dorm Party Challenges Completed: %d / %d', done, tot);
            items = cell(1, tot);
            for i = 1:tot
                if app.Completed(i)
                    items{i} = ['[Done] ' app.Challenges(i).name];
                else
                    items{i} = app.Challenges(i).name;
                end
            end
            app.DdLevel.Items = items;
        end

        function sendGameToCompare(app)
            pNow = getGameParams(app);
            pOff = pNow;
            pOff.thermostatOn = false;
            pOff.fanOn = false;
            app.CaseA     = popcornModel(pOff);
            app.CaseAName = 'Heater only';
            app.CaseB     = popcornModel(pNow);
            app.CaseBName = pick(pNow.thermostatOn, sprintf('With Thermostat (%.0f C)', pNow.T_set), 'Your Run (Thermostat OFF)');
            app.CaseBName = sprintf('%s | Fan %.0f%%', app.CaseBName, double(pNow.fanOn)*pNow.fanSpeed);
            refreshCompare(app);
            app.TabGroup.SelectedTab = app.TabCompare;
        end

        % --- Free-Play callbacks ---
        function resetFreePlay(app)
            stopTimer(app, 'free');
            app.SwFFan.Value = 'OFF'; app.SldFFan.Enable = 'off';
            app.SwFTherm.Value = 'ON';
            app.SldFPow.Value  = 850;
            app.LblFPow.Text  = 'Heater Power: 850 W';
            app.SldFMass.Value = 0.10;
            app.LblFMass.Text = 'Kernel Mass: 0.10 kg';
            app.SldFSet.Value  = 188;
            app.LblFSet.Text  = 'Thermostat Setpoint: 188 C';
            app.SldFHold.Value = 200;
            app.LblFHold.Text = 'Hold Power: 200 W';
            app.SldFAmb.Value  = 25;
            app.LblFAmb.Text  = 'Room Temperature: 25 C';
            updateFreeThermState(app);
            runFreeSim(app, true);
        end

        function updateFreeThermState(app)
            isOn = strcmp(app.SwFTherm.Value, 'ON');
            en = pick(isOn, 'on', 'off');
            app.SldFSet.Enable  = en;
            app.SldFHold.Enable = en;
        end

        function p = getFreeParams(app)
            p.thermostatOn = strcmp(app.SwFTherm.Value, 'ON');
            p.Q_heater     = app.SldFPow.Value;
            p.m_kernel     = app.SldFMass.Value;
            p.T_set        = app.SldFSet.Value;
            p.Q_hold       = app.SldFHold.Value;
            p.fanOn = strcmp(app.SwFFan.Value, 'ON');
            p.fanSpeed = app.SldFFan.Value;
            p.T_amb        = app.SldFAmb.Value;
            p.T_init       = app.SldFAmb.Value;
        end

        function runFreeSim(app, instant)
            % Calculate free-play results before starting animation playback.
            stopTimer(app, 'free');
            app.FreeRes    = popcornModel(getFreeParams(app));
            app.FreeAnim   = drawPopper(app.AxFAnim, 'init');
            app.FreePaused = false;

            if instant
                app.FreeFrame = numel(app.FreeRes.t);
                drawFreeFrame(app, app.FreeFrame);
                showFreeSummary(app);
                return;
            end

            app.FreeFrame = 1;
            app.BtnFPause.Enable = 'on';
            app.BtnFPause.Text   = 'Pause';
            app.FreeTimer = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.08, ...
                'TimerFcn', @(~,~) stepFree(app));
            start(app.FreeTimer);
        end

        function stepFree(app)
            % Advance the free-play animation by 16 stored time samples.
            if isempty(app.UIFigure) || ~isvalid(app.UIFigure)
                stopTimer(app, 'free');
                return;
            end
            if app.FreePaused
                return;
            end
            n = numel(app.FreeRes.t);
            app.FreeFrame = min(n, app.FreeFrame + 16);
            drawFreeFrame(app, app.FreeFrame);
            if app.FreeFrame >= n
                stopTimer(app, 'free');
                app.BtnFPause.Enable = 'off';
                showFreeSummary(app);
            end
        end

        function drawFreeFrame(app, k)
            r = app.FreeRes;
            f = makeFrameData(app, r, k);
            app.FreeAnim = drawPopper(app.AxFAnim, 'update', f, app.FreeAnim);
            app.LblFStats.Text = sprintf('t: %3.0fs | T_air: %5.1fC | T_k: %5.1fC | P: %5.1fkPa | Pop: %4.1f%% | E: %5.1fkJ', ...
                r.t(k), r.T_air(k), r.T_kernel(k), r.P_kPa(k), r.popped_pct(k), r.E_in(k)/1000);
            plotResults('temp',   app.AxFTemp,   r, k);
            plotResults('pop',    app.AxFPop,    r, k);
            plotResults('energy', app.AxFEnergy, r, k);
        end

        function showFreeSummary(app)
            r = app.FreeRes;
            t95 = pick(isnan(r.time_to_95), 'Did not reach 95%', sprintf('%.1f s', r.time_to_95));
            lines = {
                sprintf('Popped: %.1f%%   |   Burnt: %.1f%%   |   Time to 95%%: %s', r.final_popped, r.final_burnt, t95), ...
                sprintf('Peak Air Temp: %.1f C   |   Peak Kernel Temp: %.1f C   |   Peak Pressure: %.1f kPa', r.peak_T_air, r.peak_T_kernel, r.peak_P), ...
                sprintf('Total Energy: %.1f kJ   |   Thermal Efficiency: %.1f%%   |   1st Law Err: %.4f%%', r.total_energy_kJ, r.efficiency_pct, r.max_err_pct)
            };
            if r.peak_T_kernel >= 210 || r.final_burnt > 1
                lines{end+1} = 'Warning: Temperature entered the Burn Zone (>210 C)!';
                app.TxtFNotes.BackgroundColor = [1.00 0.93 0.93];
            elseif r.final_popped < 90
                lines{end+1} = 'Warning: Low popping yield — raise heater power or thermostat setpoint.';
                app.TxtFNotes.BackgroundColor = [1.00 0.97 0.88];
            else
                lines{end+1} = 'Status: Batch stayed within safe temperature limits.';
                app.TxtFNotes.BackgroundColor = [0.91 0.98 0.93];
            end
            app.TxtFNotes.Value = lines;
        end

        function toggleFreePause(app)
            if isempty(app.FreeTimer) || ~isa(app.FreeTimer, 'timer') || ~isvalid(app.FreeTimer)
                return;
            end
            app.FreePaused = ~app.FreePaused;
            app.BtnFPause.Text = pick(app.FreePaused, 'Resume', 'Pause');
        end

        function saveToCompare(app, whichCase)
            % Save the most recently calculated free-play run, not unsubmitted slider edits.
            if ~isfield(app.FreeRes, 't')
                runFreeSim(app, true);
            end
            p = app.FreeRes.params;
            label = pick(p.thermostatOn, ...
                sprintf('Therm ON (%.0fW/%.0fW, %.0fC, %.2fkg)', p.Q_heater, p.Q_hold, p.T_set, p.m_kernel), ...
                sprintf('Therm OFF (%.0fW, %.2fkg)', p.Q_heater, p.m_kernel));
            label = sprintf('%s | Fan %.0f%%', label, double(p.fanOn)*p.fanSpeed);
            if strcmp(whichCase, 'A')
                app.CaseA = app.FreeRes;
                app.CaseAName = label;
            else
                app.CaseB = app.FreeRes;
                app.CaseBName = label;
            end
            refreshCompare(app);
            uialert(app.UIFigure, ['Saved as Case ' whichCase ': ' label], 'Saved', 'Icon', 'success');
        end

        % --- Compare tab callbacks ---
        function loadDefaultComparison(app)
            app.CaseA     = popcornModel(struct('thermostatOn', false));
            app.CaseAName = 'Without Thermostat (Stock Dash 850 W)';
            app.CaseB     = popcornModel(struct('thermostatOn', true));
            app.CaseBName = 'With Thermostat (188 C Setpoint / 200 W Hold)';
            refreshCompare(app);
        end

        function compareFour(app)
            p = getFreeParams(app);
            names = {'Heater only'; 'Thermostat'; 'Fan only'; 'Thermostat + fan'};
            vals = zeros(4,7);
            for j = 1:4
                p.thermostatOn = mod(j-1,2)==1;
                p.fanOn = j>=3;
                r = popcornModel(p);
                vals(j,:) = [r.final_popped r.final_burnt r.time_to_95 r.total_energy_kJ r.E_fan(end)/1000 r.efficiency_pct r.peak_P];
            end
            fig = uifigure('Name','Four-way comparison','Position',[100 100 950 300]);
            grid = uigridlayout(fig,[2 1]); grid.RowHeight = {30,'1x'};
            uilabel(grid,'Text',sprintf('Same Free Play settings for all cases | Fan speed %.0f%% when enabled',p.fanSpeed));
            uitable(grid,'Data',[names num2cell(vals)],'ColumnName', ...
                {'Configuration','Popped %','Burnt %','Time to 95% (s)','Total kJ','Fan kJ','Efficiency %','Peak kPa'},'RowName',{});
        end

        function refreshCompare(app)
            % Update the summary table and three comparison plots.
            if ~isfield(app.CaseA, 't') || ~isfield(app.CaseB, 't')
                return;
            end
            a = app.CaseA;
            b = app.CaseB;
            app.LblCaseA.Text = ['Case A (Red):   ' app.CaseAName];
            app.LblCaseB.Text = ['Case B (Green): ' app.CaseBName];

            dE    = b.total_energy_kJ - a.total_energy_kJ;
            dEpct = 100 * dE / max(a.total_energy_kJ, 1e-6);

            app.TblCompare.Data = {
                'Popped [%]',          sprintf('%.1f %%', a.final_popped),    sprintf('%.1f %%', b.final_popped),    sprintf('%+.1f %%', b.final_popped - a.final_popped);
                'Burnt [%]',           sprintf('%.1f %%', a.final_burnt),     sprintf('%.1f %%', b.final_burnt),     sprintf('%+.1f %%', b.final_burnt - a.final_burnt);
                'Peak Air Temp [C]',   sprintf('%.1f C',  a.peak_T_air),      sprintf('%.1f C',  b.peak_T_air),      sprintf('%+.1f C',  b.peak_T_air - a.peak_T_air);
                'Peak Kernel Temp [C]',sprintf('%.1f C',  a.peak_T_kernel),   sprintf('%.1f C',  b.peak_T_kernel),   sprintf('%+.1f C',  b.peak_T_kernel - a.peak_T_kernel);
                'Peak Pressure [kPa]', sprintf('%.1f kPa',a.peak_P),          sprintf('%.1f kPa',b.peak_P),          sprintf('%+.1f kPa',b.peak_P - a.peak_P);
                'Energy Used [kJ]',    sprintf('%.1f kJ', a.total_energy_kJ), sprintf('%.1f kJ', b.total_energy_kJ), sprintf('%+.1f kJ (%.0f%%)', dE, dEpct);
                'Efficiency [%]',      sprintf('%.1f %%', a.efficiency_pct),  sprintf('%.1f %%', b.efficiency_pct),  sprintf('%+.1f %%', b.efficiency_pct - a.efficiency_pct)
            };

            plotResults('compare', app.AxCTemp, app.AxCPop, app.AxCPow, a, b);
        end

        function f = makeFrameData(~, r, k)
            % Extract one time sample for drawPopper. The full result stays
            % available for plotting the history from time zero to frame k.
            f.t = r.t(k);
            f.T_air = r.T_air(k);
            f.T_kernel = r.T_kernel(k);
            f.P_kPa = r.P_kPa(k);
            f.Q_in = r.Q_in(k);
            f.popped_pct = r.popped_pct(k);
            f.burnt_pct = r.burnt_pct(k);
            f.mode = r.mode(k);
            f.T_set = r.params.T_set;
            f.fanSpeed = double(r.params.fanOn)*r.params.fanSpeed;
            f.fanPower = r.W_fan(k);
        end

        function stopTimer(app, whichOne)
            % Release the selected timer so old callbacks do not continue running.
            if strcmp(whichOne, 'game')
                if ~isempty(app.GameTimer) && isa(app.GameTimer, 'timer') && isvalid(app.GameTimer)
                    stop(app.GameTimer);
                    delete(app.GameTimer);
                end
                app.GameTimer = [];
            else
                if ~isempty(app.FreeTimer) && isa(app.FreeTimer, 'timer') && isvalid(app.FreeTimer)
                    stop(app.FreeTimer);
                    delete(app.FreeTimer);
                end
                app.FreeTimer = [];
            end
        end
    end
end

function val = pick(cond, a, b)
    if cond
        val = a;
    else
        val = b;
    end
end
