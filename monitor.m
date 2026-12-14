%% Distribution transformer: unbalanced load, thermal model and alerts (dark mode)
% 100 kVA, 415 V LV, ONAN. Thermal model simplified from IEC 60076-7.
clear; clc; close all; rng(42);

t   = (0:1:2*24*60-1)'/60;            % 48 h at 1 min; day 1 is warm-up only
day = (1441:2880)';  h = t(day) - 24;
S_rated = 100e3; V_LL = 415; V_LN = V_LL/sqrt(3);
I_rated = S_rated/(sqrt(3)*V_LL);     pf = 0.9;

base = [.35 .32 .30 .30 .32 .42 .58 .70 .68 .55 .48 .45 .46 .45 .44 .45 .50 .62 .80 .92 .95 .85 .65 .48 .35];
amb  = [25 24 24 23 23 23 24 26 28 30 32 34 35 36 36 35 34 32 30 29 28 27 26 26 25];
b  = interp1(0:24, base, mod(t,24), 'pchip');
Ta = interp1(0:24, amb,  mod(t,24), 'pchip');

names = {'Balanced','Unbalanced','Overload','Rebalanced'};
mult  = [0.78 0.78 0.78; 1.15 0.85 0.65; 1.45 1.35 1.25; 0.90 0.85 0.90];
noise = 1 + 0.01*randn(numel(t),3);   % same noise in every case

warnT = [80 10 90]; critT = [100 20 105]; hys = [5 2 3]; hold_min = 15;
what = {'Loading','Unbalance','Top-oil temp'}; unit = {'%','%',' C'};
sev  = {'CLEARED','WARNING','CRITICAL'}; ph = 'RYB';

bg = [0.08 0.08 0.10]; ax = [0.12 0.12 0.15]; tx = [0.95 0.95 0.95];
r = [1 .28 .28]; y = [1 .85 .2]; bl = [.25 .65 1]; w = [.85 .85 .85]; o = [1 .55 .15];
f = figure('Name','All cases','Color',bg,'Position',[20 40 1600 900],'InvertHardcopy','off');

for s = 1:numel(names)
    I = (b .* mult(s,:) .* noise) * (S_rated/3) / V_LN;        % R, Y, B (A)
    In = abs(I * exp(1j*([0; -2*pi/3; 2*pi/3] - acos(pf))));   % neutral (A)
    Iav = mean(I,2);
    unb = 100*max(abs(I - Iav),[],2)./Iav;
    K = I/I_rated;  Kmax = max(K,[],2);

    % Thermal model (tau in minutes)
    To_ss = 55*((1 + 5*mean(K.^2,2))/6).^0.8;
    Hs_ss = 23*Kmax.^1.6;
    To = zeros(size(t)); dH = To;
    To(1) = Ta(1) + To_ss(1); dH(1) = Hs_ss(1);
    for k = 2:numel(t)
        To(k) = To(k-1) + (Ta(k) + To_ss(k) - To(k-1))/180;
        dH(k) = dH(k-1) + (Hs_ss(k) - dH(k-1))/8;
    end
    Th = To + dH;
    life = sum(2.^((Th(day) - 98)/6))/60;   % equivalent ageing hours

    % Alerts: 15-min persistence with hysteresis
    v = [100*Kmax, unb.*(Iav > 0.2*I_rated), To];
    L = zeros(numel(t),3); c1 = [0 0 0]; c2 = [0 0 0]; now = [0 0 0];
    for k = 1:numel(t)
        c1 = (c1 + 1).*(v(k,:) > warnT);
        c2 = (c2 + 1).*(v(k,:) > critT);
        for i = 1:3
            if now(i) == 2 && v(k,i) < critT(i) - hys(i), now(i) = 1; end
            if now(i) == 1 && v(k,i) < warnT(i) - hys(i), now(i) = 0; end
            if c2(i) >= hold_min, now(i) = 2;
            elseif c1(i) >= hold_min, now(i) = max(now(i),1); end
        end
        L(k,:) = now;
    end
    I = I(day,:); In = In(day); unb = unb(day); v = v(day,:); L = L(day,:);
    To = To(day); Th = Th(day);

    fprintf('\n=== %s ===\n', names{s});
    fprintf('Peak loading %.0f%%, top oil %.0f C, hot spot %.0f C, life used %.1f h\n', ...
            max(v(:,1)), max(To), max(Th), life);
    prev = [0 0 0];
    for k = 1:numel(h)
        for i = 1:3
            if L(k,i) ~= prev(i)
                [~,p] = max(I(k,:));
                if L(k,i) < prev(i), act = 'monitor';
                elseif unb(k) > 10,  act = ['shift load off phase ' ph(p)];
                else,                act = 'reduce load / plan upgrade'; end
                when = 'at';  if k == 1, when = 'active at'; end
                m = k - 1;
                fprintf('%-9s %02d:%02d | %-12s | %-8s | %.1f%s | heaviest %c | %s\n', when, ...
                    floor(m/60), mod(m,60), what{i}, sev{L(k,i)+1}, v(k,i), unit{i}, ph(p), act);
                prev(i) = L(k,i);
            end
        end
    end

    % One column per case
    subplot(4,4,s); hold on
    plot(h,I(:,1),'Color',r); plot(h,I(:,2),'Color',y); plot(h,I(:,3),'Color',bl)
    plot(h,In,'--','Color',w); yline(I_rated,':','Color',[.85 .4 1],'LineWidth',1.8)
    ylim([0 220]); title(sprintf('%s (peak %.0f%%)', names{s}, max(v(:,1))))
    if s == 1, ylabel({'Current (A)','R red, Y yellow, B blue','neutral dashed'}); end

    subplot(4,4,4+s); hold on
    plot(h,unb,'Color',o,'LineWidth',1.4)
    yline(10,'--','Color',y); yline(20,'--','Color',r); ylim([0 40])
    if s == 1, ylabel({'Unbalance (%)','warn 10, critical 20'}); end

    subplot(4,4,8+s); hold on
    plot(h,Th,'Color',r); plot(h,To,'Color',bl); plot(h,Ta(day),':','Color',w)
    yline(90,'--','Color',y); yline(105,'--','Color',o); ylim([0 140])
    title(sprintf('Life used: %.1f h', life))
    if s == 1, ylabel({'Temperature (C)','hot spot red, top oil blue','ambient dotted'}); end

    subplot(4,4,12+s); hold on
    stairs(h,L(:,1),'Color',r,'LineWidth',2.2); stairs(h,L(:,2),'Color',o,'LineWidth',1.6)
    stairs(h,L(:,3),'Color',bl,'LineWidth',1.6)
    ylim([-0.2 2.2]); yticks(0:2); yticklabels({'OK','Warn','Crit'}); xlabel('Hour of day')
    if s == 1, ylabel({'Alerts: loading red','unbalance orange','top oil blue'}); end
end

set(findall(f,'Type','axes'),'Color',ax,'XColor',tx,'YColor',tx,'XLim',[0 24], ...
    'XTick',0:6:24,'XGrid','on','YGrid','on','GridColor',[.6 .6 .65]);
set(findall(f,'Type','text'),'Color',tx);
print(f,'DT_all_cases.png','-dpng','-r200');