%% Export_world_koo.m
% Export_koo.m과 같고, gver로 고른 결과를 내보낸다. 전체 충격 계열(eps_all)을 추가로 저장
% 추정 결과(.mat)에서 충격 계열, 가중치, IRF 요약을 엑셀·CSV로 내보낸다 (svar_diff.do 7~8절과 같은 구성)
% 추정과 분리된 파일이라 Application을 다시 돌리지 않고 단독으로 실행할 수 있다
% 입력: Output\KOR_nsr_korea<tag>.mat, Output\KOR_nsr_global<tag>.mat
% 출력: Output\shocks_KOR_nsr<tag>.xlsx  summary, info, 가중치, 드로우별 충격 (넓은 형태)
%       Output\shocks_A_nsr<tag>.csv    한국 블록 드로우별 U, F (긴 형태, Stata용)
%       Output\shocks_B_nsr<tag>.csv    글로벌 블록 드로우별 UP*, UF*, F* (긴 형태, Stata용)
%       Output\irf_KOR_nsr<tag>.csv     충격 × 변수 × 지평별 가중 16·50·84분위와 Fry-Pagan 모형
%       Output\eps_med_nsr<tag>.csv     2단계 LP에 쓸 충격 계열 (ym, U·F·UP*·UF*·F* 표준화 중앙값)   %%% [수정]

clear; clc
addpath('functions')

gver = 'world';             % 'us' / 'world' (Application_world_koo.m과 같게)
epu  = 'lgepu';             % world의 정책 불확실성. 'lgepu': 글로벌 EPU / 'lgepux': 한국 몫을 뺀 글로벌 EPU / 'lusepu': 미국 EPU
if strcmp(gver,'us'), epu = 'lusepu'; end
tag  = ['_kr4g2_2607_' gver strrep(['_' epu(2:end)],'_usepu','') '_lev'];  % 추정 파일 이름 뒤 태그. 기준 스펙 '', 한국 블록 p = 4 스펙 '_krlag4'
if strcmp(gver,'us'), tag = strrep(tag,'_us_lev','_us_ssr_lev'); end   % 미국 버전 금리는 그림자금리
H    = 48;                  % IRF 요약 지평 (개월)
wide = 1;                   % 1이면 엑셀에 드로우별 충격 시트(넓은 형태)도 저장. 시트당 수십 초 걸림


%% 1. 불러오기

vs = {'Draws_Shocks','Draws_IRFs','w_save','RF_save','tz','shockNames','varNames'};
K = load(fullfile('Output', ['KOR_nsr_korea'  tag '.mat']), vs{:});
G = load(fullfile('Output', ['KOR_nsr_global' tag '.mat']), vs{:});
wK = K.w_save(:);   NK = numel(wK);
wG = G.w_save(:);   NG = numel(wG);

% 충격 열 번호는 이름으로 찾는다 (한국 1 S, 2 D, 3 MP, 4 F, 5 U / 글로벌 1 S*, 2 D*, 3 MP*, 4 F*, 5 UF*, 6 UP*)
jU  = find(strcmp(K.shockNames, 'U'));
jF  = find(strcmp(K.shockNames, 'F'));
jUP = find(strcmp(G.shockNames, 'UP*'));
jUF = find(strcmp(G.shockNames, 'UF*'));
jFg = find(strcmp(G.shockNames, 'F*'));

ymK = cellstr(datestr(K.tz, 'yyyy-mm'));
ymG = cellstr(datestr(G.tz, 'yyyy-mm'));


%% 2. Fry-Pagan 모형: 가중 중앙값 IRF에 가장 가까운 채택 모형
% 한국 블록은 U, 글로벌 블록은 UP*의 IRF(전 변수 × 0~H) 기준 (svar_diff.do와 같음)
% svar_diff.do의 UP* 기준에는 한국 변수 반응도 들어갔지만, 여기는 글로벌 8변수 반응만 쓴다

IRU  = reshape(permute(K.Draws_IRFs(:, jU,  1:H+1, :), [4 1 3 2]), NK, []);   % 행 = 드로우, 열 = 변수 × 지평
IRUP = reshape(permute(G.Draws_IRFs(:, jUP, 1:H+1, :), [4 1 3 2]), NG, []);
jA = fpidx(IRU,  wK);
jB = fpidx(IRUP, wG);


%% 3. summary 시트: 월별 가중 중앙값, Pr(>0), Fry-Pagan (두 블록을 날짜 기준으로 맞춤)

[tzc, iK, iG] = intersect(K.tz, G.tz);
EU  = squeeze(K.Draws_Shocks(iK, jU,  :));
EF  = squeeze(K.Draws_Shocks(iK, jF,  :));
EUP = squeeze(G.Draws_Shocks(iG, jUP, :));
EUF = squeeze(G.Draws_Shocks(iG, jUF, :));
EFg = squeeze(G.Draws_Shocks(iG, jFg, :));
med = @(E, w) arrayfun(@(t) wquant(E(t, :)', w, 0.5), (1:size(E, 1))');
ym  = cellstr(datestr(tzc, 'yyyy-mm'));

S = table(ym, med(EU, wK), (EU > 0)*wK/sum(wK), EU(:, jA), med(EF, wK), EF(:, jA), ...
          med(EUP, wG), (EUP > 0)*wG/sum(wG), EUP(:, jB), med(EUF, wG), med(EFg, wG), ...
          'VariableNames', {'ym','epsU_med','prU_pos','epsU_fp','epsF_med','epsF_fp', ...
                            'epsUP_med','prUP_pos','epsUP_fp','epsUF_med','epsFg_med'});

% 나머지 식별 충격(국내 S, D, MP / 글로벌 S*, D*, MP*)의 월별 가중 중앙값. 글로벌은 이름 뒤에 g
xK = setdiff(reshape(K.shockNames, 1, []), {'U','F'}, 'stable');
xG = setdiff(reshape(G.shockNames, 1, []), {'UP*','UF*','F*'}, 'stable');
nmG = @(s) [strrep(s, '*', '') 'g'];
for k = 1:numel(xK)
    S.(['eps' xK{k} '_med']) = med(squeeze(K.Draws_Shocks(iK, find(strcmp(K.shockNames, xK{k})), :)), wK);
end
for k = 1:numel(xG)
    S.(['eps' nmG(xG{k}) '_med']) = med(squeeze(G.Draws_Shocks(iG, find(strcmp(G.shockNames, xG{k})), :)), wG);
end

fX = fullfile('Output', ['shocks_KOR_nsr' tag '.xlsx']);
for k = 1:10                               % 이전 실행에서 남은 시트가 섞이지 않게. 잠겨 있으면 1초씩 다시 시도
    if ~exist(fX, 'file'), break; end
    wst = warning('off', 'all');  delete(fX);  warning(wst);
    if exist(fX, 'file'), pause(1); end
end
if exist(fX, 'file')                        % 끝까지 잠겨 있으면 시각을 붙인 새 이름으로 저장
    fX = strrep(fX, '.xlsx', ['_' datestr(now, 'mmdd_HHMMSS') '.xlsx']);
    fprintf('기존 엑셀이 잠겨 있어 새 이름으로 저장: %s\n', fX);
end
writetable(S, fX, 'Sheet', 'summary');

%%% [수정] 2단계 LP에 쓸 충격 계열: 국내 U, F와 글로벌 UP*, UF*, F*의 월별 가중 중앙값을 각각 표준편차 1로 맞춘 것 (두 블록 공통 기간)
%%%        Fry-Pagan 계열은 대표 드로우가 바뀌면 크게 달라져서(같은 스펙 재추출 간 상관 0.60) 중앙값(0.997)을 쓴다
mz = @(m) m / std(m);
fU = fullfile('Output', ['eps_med_nsr' tag '.csv']);
writetable(table(ym, mz(med(EU, wK)), mz(med(EF, wK)), mz(med(EUP, wG)), mz(med(EUF, wG)), mz(med(EFg, wG)), ...
                 'VariableNames', {'ym','epsU_med_std','epsF_med_std','epsUP_med_std','epsUF_med_std','epsFg_med_std'}), fU);

% 식별한 충격 전체의 월별 가중 중앙값 (각각 표준편차 1). 열 이름은 국내 S·D·MP·F·U, 글로벌은 뒤에 g
Ea = table(ym, 'VariableNames', {'ym'});
for k = 1:numel(K.shockNames)
    Ea.(K.shockNames{k}) = mz(med(squeeze(K.Draws_Shocks(iK, k, :)), wK));
end
for k = 1:numel(G.shockNames)
    Ea.([strrep(G.shockNames{k}, '*', '') 'g']) = mz(med(squeeze(G.Draws_Shocks(iG, k, :)), wG));
end
writetable(Ea, fullfile('Output', ['eps_all_nsr' tag '.csv']));


%% 4. info 시트: 블록별 채택 수, ESS, 서로 다른 축약형 추출 수, 표본, Fry-Pagan 드로우 번호

info = table({'korea'; 'global'}, [NK; NG], ...
             [sum(wK)^2/sum(wK.^2); sum(wG)^2/sum(wG.^2)], ...
             [numel(unique(K.RF_save)); numel(unique(G.RF_save))], ...
             {ymK{1}; ymG{1}}, {ymK{end}; ymG{end}}, [jA; jB], ...
             'VariableNames', {'block','draws','ESS','unique_rf','first_month','last_month','fp_draw'});
writetable(info, fX, 'Sheet', 'info');


%% 5. 가중치 시트, 드로우별 충격 시트 (넓은 형태: 행 = 월, 열 = 드로우. svar_diff.do 8절과 같음)

writetable(table((1:NK)', wK, K.RF_save(:), 'VariableNames', {'draw','w','rfdraw'}), fX, 'Sheet', 'A_weights');
writetable(table((1:NG)', wG, G.RF_save(:), 'VariableNames', {'draw','w','rfdraw'}), fX, 'Sheet', 'B_weights');

if wide == 1
    fprintf('드로우별 충격 시트 11개를 저장하는 중. 몇 분 걸린다\n');
    wt = @(E, ymb, nm) [table(ymb, 'VariableNames', {'ym'}), ...
         array2table(E, 'VariableNames', arrayfun(@(k) sprintf('%s%d', nm, k), 1:size(E, 2), 'UniformOutput', false))];
    writetable(wt(squeeze(K.Draws_Shocks(:, jU,  :)), ymK, 'epsU'),  fX, 'Sheet', 'A_epsU');
    writetable(wt(squeeze(K.Draws_Shocks(:, jF,  :)), ymK, 'epsF'),  fX, 'Sheet', 'A_epsF');
    writetable(wt(squeeze(G.Draws_Shocks(:, jUP, :)), ymG, 'epsUP'), fX, 'Sheet', 'B_epsUP');
    writetable(wt(squeeze(G.Draws_Shocks(:, jUF, :)), ymG, 'epsUF'), fX, 'Sheet', 'B_epsUF');
    writetable(wt(squeeze(G.Draws_Shocks(:, jFg, :)), ymG, 'epsFg'), fX, 'Sheet', 'B_epsFg');
    for k = 1:numel(xK)
        writetable(wt(squeeze(K.Draws_Shocks(:, find(strcmp(K.shockNames, xK{k})), :)), ymK, ['eps' xK{k}]), fX, 'Sheet', ['A_eps' xK{k}]);
    end
    for k = 1:numel(xG)
        writetable(wt(squeeze(G.Draws_Shocks(:, find(strcmp(G.shockNames, xG{k})), :)), ymG, ['eps' nmG(xG{k})]), fX, 'Sheet', ['B_eps' nmG(xG{k})]);
    end
end


%% 6. Stata용 긴 형태 CSV: draw, w, rfdraw, ym, 충격 (svar_diff.do shocks_A_diff, shocks_B_diff와 같은 구성)
% Stata: import delimited using "shocks_A_nsr.csv", clear  →  gen mdate = monthly(ym, "YM")

TK = numel(K.tz);
A = table(kron((1:NK)', ones(TK, 1)), kron(wK, ones(TK, 1)), kron(K.RF_save(:), ones(TK, 1)), repmat(ymK, NK, 1), ...
          reshape(squeeze(K.Draws_Shocks(:, jU, :)), [], 1), reshape(squeeze(K.Draws_Shocks(:, jF, :)), [], 1), ...
          'VariableNames', {'draw','w','rfdraw','ym','epsU','epsF'});
writetable(A, fullfile('Output', ['shocks_A_nsr' tag '.csv']));

TG = numel(G.tz);
B = table(kron((1:NG)', ones(TG, 1)), kron(wG, ones(TG, 1)), kron(G.RF_save(:), ones(TG, 1)), repmat(ymG, NG, 1), ...
          reshape(squeeze(G.Draws_Shocks(:, jUP, :)), [], 1), reshape(squeeze(G.Draws_Shocks(:, jUF, :)), [], 1), ...
          reshape(squeeze(G.Draws_Shocks(:, jFg, :)), [], 1), ...
          'VariableNames', {'draw','w','rfdraw','ym','epsUP','epsUF','epsFg'});
writetable(B, fullfile('Output', ['shocks_B_nsr' tag '.csv']));


%% 7. IRF 요약 CSV: 충격 × 변수 × 지평별 가중 16·50·84분위와 Fry-Pagan 모형
% 1 s.d. 충격에 대한 수준 반응 (수준 변수라 누적하지 않음). 글로벌 충격의 한국 변수 반응은 아직 계산하지 않음

blk = {K, wK, jA, [{'U', 'F'}, xK]; G, wG, jB, [{'UP*', 'UF*', 'F*'}, xG]};
R = [];  nmS = {};  nmV = {};
for b = 1:2
    Bk = blk{b, 1};  w = blk{b, 2};  jfp = blk{b, 3};
    for s = blk{b, 4}
        js = find(strcmp(Bk.shockNames, s{1}));
        for v = 1:size(Bk.Draws_IRFs, 1)
            x = reshape(Bk.Draws_IRFs(v, js, 1:H+1, :), H+1, []);     % 지평 × 드로우
            for h = 0:H
                xh = x(h+1, :)';
                R = [R; h, wquant(xh, w, 0.16), wquant(xh, w, 0.5), wquant(xh, w, 0.84), xh(jfp)];
                nmS{end+1, 1} = s{1};
                nmV{end+1, 1} = Bk.varNames{v};
            end
        end
    end
end
I = [table(nmS, nmV, 'VariableNames', {'shock','var'}), ...
     array2table(R, 'VariableNames', {'h','q16','q50','q84','fp'})];
writetable(I, fullfile('Output', ['irf_KOR_nsr' tag '.csv']));


%% 8. 확인 출력

fprintf('\n내보내기 완료 (tag = ''%s'')\n', tag);
fprintf('  한국: 드로우 %d, ESS %.1f, %s ~ %s\n', NK, info.ESS(1), ymK{1}, ymK{end});
fprintf('  글로벌: 드로우 %d, ESS %.1f, %s ~ %s\n', NG, info.ESS(2), ymG{1}, ymG{end});
fprintf('  summary %d개월 (%s ~ %s), Fry-Pagan 드로우: 한국 %d, 글로벌 %d\n', numel(ym), ym{1}, ym{end}, jA, jB);
fprintf('  2단계 LP용 충격 계열: %s (U, F, UP*, UF*, F* 가중 중앙값, 각각 표준화)\n', fU);   %%% [수정]
