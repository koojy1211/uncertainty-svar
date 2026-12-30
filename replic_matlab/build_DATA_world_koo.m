% build_DATA_world_koo.m
% DATA_world.xlsx 생성. build_DATA_koo.m에 world 변수(lwip, wsir, lwcpi, lgepu)만 추가한 판. replic_matlab 폴더에서 실행
% 원자료는 ..\data. RATE_DXY.xlsx는 prep_rate_dxy.py로 먼저 만들어 둔다
% CPI_SA.xlsx는 EViews X-13으로 만든 계절조정 CPI (1990M1–2026M9)
% 기존 DATA_world.xlsx는 DATA_world_prev.xlsx로 복사해 두고, 공통 열 차이를 출력한 뒤 덮어쓴다

clear;

DD  = fullfile('..','data');
OUT = fullfile(DD,'DATA_world.xlsx');
IDX = (datetime(2000,1,1):calmonths(1):datetime(2026,7,1))';   % 끝은 KR EPU, EBP, 중국·한국 IP가 결정
IDX.Format = 'yyyy-MM-dd';
T   = numel(IDX);
ym  = string(year(IDX)) + "m" + string(month(IDX));


%% 원자료 읽기

sx   = sys_export(fullfile(DD,'0929_data.xlsx'), 'Sheet2');
cx   = sys_export(fullfile(DD,'call.xlsx'), 'Sheet1');
cpbf = fullfile(DD,'CPB-world-trade-monitor-july-2026.xlsx');

% EBP·GZ 스프레드 (연준 FEDS Notes, 같은 파일)
f  = fullfile(DD,'ebp_csv.csv');
o  = detectImportOptions(f,'VariableNamingRule','preserve');
o  = setvartype(o,'date','char');
eb = readtable(f,o);
eb_d = datetime(eb.date,'InputFormat','M/d/yyyy');

% 미국 EPU (뉴스 기반)
f  = fullfile(DD,'US_Policy_Uncertainty_Data.xlsx');
o  = detectImportOptions(f,'Sheet','Main News Index','VariableNamingRule','preserve');
o  = setvartype(o,{'Year','Month'},'char');
us = readtable(f,o);
yr = str2double(us.Year);  mo = str2double(us.Month);
ok = ~isnan(yr) & ~isnan(mo);
us_s = struct('d',datetime(yr(ok),mo(ok),1),'v',us.News_Based_Policy_Uncert_Index(ok));

% 한국 EPU
f  = fullfile(DD,'Korea_Policy_Uncertainty_Data.xlsx');
o  = detectImportOptions(f,'Sheet','SK EPU Index Entire Period','VariableNamingRule','preserve');
o  = setvartype(o,'Date','char');
kr = readtable(f,o);
s  = string(kr.Date);                                   % 'm/yyyy'
mo = str2double(extractBefore(s,'/'));  yr = str2double(extractAfter(s,'/'));
ok = ~isnan(mo) & ~isnan(yr);
kv = kr.("New South Koean EPU Index");
kr_s = struct('d',datetime(yr(ok),mo(ok),1),'v',kv(ok));

% MACRO (date = yyyymm)
f  = fullfile(DD,'MACRO.xlsx');
o  = detectImportOptions(f,'Sheet','월별','VariableNamingRule','preserve');
o  = setvartype(o,'date','char');
o  = setvartype(o, setdiff(o.VariableNames, {'date'}, 'stable'), 'double');
mc = readtable(f,o);
s  = string(mc.date);
ok = strlength(s) >= 6;
mc_d = NaT(height(mc),1);
mc_d(ok) = datetime(str2double(extractBetween(s(ok),1,4)), str2double(extractBetween(s(ok),5,6)), 1);

% RATE_DXY (prep_rate_dxy.py 결과)
f  = fullfile(DD,'RATE_DXY.xlsx');
o  = detectImportOptions(f,'Sheet','월별','VariableNamingRule','preserve');
o  = setvartype(o, setdiff(o.VariableNames, {'date','ym'}, 'stable'), 'double');
rd = readtable(f,o);
rd_d = todt(rd.date);

% VKOSPI200 월평균
f  = fullfile(DD,'VKOSPI200_F.xlsx');
o  = detectImportOptions(f,'Sheet','월별','VariableNamingRule','preserve');
o  = setvartype(o,'월','char');
vk = readtable(f,o);
vk_d = datetime(string(vk.('월')),'InputFormat','yyyy-MM');

% KOSPI200 일별 (Stata 118 형식). 못 읽으면 k200_eop만 비운다
try
    k200 = read_dta118(fullfile(DD,'KOSPI200_DAILY.dta'),'k200','dstr');
catch ME
    warning('KOSPI200_DAILY.dta 읽기 실패 (%s). k200_eop는 비워 둔다', ME.message);
    k200 = struct('d',NaT(0,1),'v',zeros(0,1));
end

% CPI 계절조정 (EViews가 시트 범위를 A1로 적어 두므로 범위를 직접 지정해 다시 읽는다)
f  = fullfile(DD,'CPI_SA.xlsx');
cs = readtable(f,'VariableNamingRule','preserve');
if ~ismember('cpi_d11',cs.Properties.VariableNames) || height(cs) < 400
    cs = readtable(f,'Range','A1:D1000','VariableNamingRule','preserve');
end
if ~ismember('cpi_d11',cs.Properties.VariableNames) || sum(~isnan(cs.cpi_d11)) < 400
    error('CPI_SA.xlsx를 제대로 읽지 못했다. Excel로 열어 한 번 저장한 뒤 다시 실행');
end
cs_d = todt(cs.('_date_'));

% 미국 CPI (FRED CPIAUCSL, SA). 2025M10은 미발표라 앞뒤 달 로그 선형보간
f  = fullfile(DD,'CPIAUCSL.xlsx');
o  = detectImportOptions(f,'Sheet','Monthly','VariableNamingRule','preserve');
o  = setvartype(o,'CPIAUCSL','double');
uc = readtable(f,o);
uc_d = todt(uc.observation_date);
uc_v = uc.CPIAUCSL;
k = find(year(uc_d) == 2025 & month(uc_d) == 10);
if isscalar(k) && isnan(uc_v(k))
    uc_v(k) = sqrt(uc_v(k-1)*uc_v(k+1));
end


% 미국 그림자금리 (Krippner, 월평균)
C  = readcell(fullfile(DD,'SSR_Estimates_20260828.xlsx'),'Sheet','D. Monthly average SSR series');
H  = strs(C);
[r0, c0] = find(H == "US SSR", 1);
if isempty(r0), error('SSR 시트에서 US SSR을 못 찾음'); end
sd = cellfun(@ymd1, C(r0+1:end, c0-1));                   % yyyymmdd
ss = cellfun(@num1, C(r0+1:end, c0));
ok = ~isnan(sd);
ss_s = struct('d',datetime(floor(sd(ok)/10000), mod(floor(sd(ok)/100),100), 1),'v',ss(ok));


%% 메인 모형 변수 (원단위)

L = struct();
L.usip    = align_m(sx('BBG-BBG-IP_Index'), IDX);
L.chn     = align_m(cpb_row(cpbf,'inpro_out','ipz_cn_qnmi_sm'), IDX);
L.oil     = mmean(sx('NECOS-701U003-D-4010102'), IDX);
L.us2y    = align_m(sx('FRED-115-GS2'), IDX);
L.us_ssr  = align_m(ss_s, IDX);                                     % 미국 그림자금리 (미국 버전 글로벌 금리)
L.ebp     = align_m(struct('d',eb_d,'v',eb.ebp), IDX);
L.gz      = align_m(struct('d',eb_d,'v',eb.gz_spread), IDX);     % 글로벌 신용 변수 (EBP → GZ)
L.uscpi   = align_m(struct('d',uc_d,'v',uc_v), IDX);                % 미국 CPI (글로벌 공급 충격 식별용)
L.vix     = mmean(sx('BBG-BBG-VIX_Index'), IDX);
L.usepu   = align_m(us_s, IDX);
L.dxy     = align_m(struct('d',rd_d,'v',rd.dxy), IDX);
L.ip      = align_m(sx('NECOS-901U033-M-A00-2'), IDX);
L.cpi     = align_m(struct('d',cs_d,'v',cs.cpi_d11), IDX);          % X-13 계절조정 (D11)
L.kr_call = mmean(cx('NECOS-817U002-D-010101000'), IDX);
L.spread  = align_m(struct('d',rd_d,'v',rd.spread), IDX);
L.fx      = mmean(sx('NECOS-731U003-D-0000003'), IDX);              % 원/달러 종가 15:30
L.krepu   = align_m(kr_s, IDX);


%% World 변수 (미국·유로지역·일본·중국, 한국의 무역액 비중으로 가중평균)

% 무역비중: 수출+수입의 직전 12개월 합(당월 포함). 열 순서 = 미국, 유럽, 일본, 중국
C  = readcell(fullfile(DD,'미일중유럽_교역액_억달러_월별.xlsx'));
h  = string(C(1,:));
ty = cellfun(@yr1,  C(2:end, h == "기준년도"));
tm = cellfun(@num1, C(2:end, h == "기준월"));
tr = string(C(2:end, h == "경제권별"));
tv = cellfun(@num1, C(2:end, h == "교역액"));
RG = ["미국","EU(27,영국제외)","일본","중국"];
kt = ty*12 + tm;
kw = year(IDX)*12 + month(IDX);
TS = NaN(T,4);
for j = 1:4
    for t = 1:T
        sel = tr == RG(j) & kt > kw(t)-12 & kt <= kw(t);
        if nnz(sel) ~= 12 || any(isnan(tv(sel))), error('무역액 결측: %s, %s', RG(j), ym(t)); end
        TS(t,j) = sum(tv(sel));
    end
end
WT = TS ./ sum(TS,2);

% 생산: CPB 산업생산 (한국이 포함된 World 지수는 쓰지 않는다)
ipc = {'ipz_us_qnmi_sm','ipz_e6_qnmi_sm','ipz_jp_qnmi_sm','ipz_cn_qnmi_sm'};
WI  = NaN(T,4);
for j = 1:4, WI(:,j) = align_m(cpb_row(cpbf,'inpro_out',ipc{j}), IDX); end

% 물가: 미국 CPIAUCSL, 나머지는 Haver (모두 SA)
C  = readcell(fullfile(DD,'Haver_world_data.xlsx'));
hc = strs(C(1,:));
hd = cellfun(@num1, C(2:end,1));                          % yyyymm
ok = hd > 190000 & hd < 210000;
hd = datetime(floor(hd(ok)/100), mod(hd(ok),100), 1);
cpc = {'','H023HICP@EUDATA','JPCIJ2@JAPAN','H924PC@EMERGEPR'};
WP  = NaN(T,4);
WP(:,1) = L.uscpi;
for j = 2:4
    k = find(hc == cpc{j});
    if ~isscalar(k), error('Haver 계열을 못 찾음: %s', cpc{j}); end
    x = cellfun(@num1, C(2:end,k));
    WP(:,j) = align_m(struct('d',hd,'v',x(ok)), IDX);
end

% 금리: 미국·유로·일본은 Krippner 그림자금리(월평균), 중국은 BIS 정책금리(월말, 2019M8부터 1년 LPR)
C  = readcell(fullfile(DD,'SSR_Estimates_20260828.xlsx'),'Sheet','D. Monthly average SSR series');
H  = strs(C);
[r0, c0] = find(H == "US SSR", 1);
if isempty(r0) || ~isequal(H(r0,c0+(1:2)), ["Euro-area SSR","Japan SSR"]), error('SSR 시트 머리글이 예상과 다름'); end
sd = cellfun(@ymd1, C(r0+1:end, c0-1));                   % yyyymmdd
ok = ~isnan(sd);
sd = datetime(floor(sd(ok)/10000), mod(floor(sd(ok)/100),100), 1);
WR = NaN(T,4);
for j = 1:3
    x = cellfun(@num1, C(r0+1:end, c0+j-1));
    WR(:,j) = align_m(struct('d',sd,'v',x(ok)), IDX);
end
C  = readcell(fullfile(DD,'BIS_CN_policy_rate.xlsx'),'Sheet','Table');
bd = cellfun(@ymd1, C(2:end,1));
bv = cellfun(@num1, C(2:end,2));
ok = ~isnan(bd);
WR(:,4) = align_m(struct('d',datetime(floor(bd(ok)/10000), mod(floor(bd(ok)/100),100), 1),'v',bv(ok)), IDX);

if any(isnan([WI WP WR]),'all'), error('World 원자료에 결측이 있다'); end

% 생산·물가는 로그증가율을 가중평균해 지수로 누적 (2000M1 = 100), 금리는 수준을 가중평균
L.wip  = 100*exp(cumsum(sum(WT .* [zeros(1,4); diff(log(WI))], 2)));
L.wsir = sum(WT .* WR, 2);
L.wcpi = 100*exp(cumsum(sum(WT .* [zeros(1,4); diff(log(WP))], 2)));

% 정책 불확실성: 글로벌 EPU (GEPU, 경상 GDP 가중). 한국이 포함된 지수라 한국 몫을 뺀 gepux도 같이 만든다
f  = fullfile(DD,'Global_Policy_Uncertainty_Data.xlsx');
o  = detectImportOptions(f,'VariableNamingRule','preserve');
o  = setvartype(o,{'Year','Month'},'char');
o  = setvartype(o,{'GEPU_current'},'double');
ge = readtable(f,o);
yr = str2double(ge.Year);  mo = str2double(ge.Month);
ok = ~isnan(yr) & ~isnan(mo);
L.gepu  = align_m(struct('d',datetime(yr(ok),mo(ok),1),'v',ge.GEPU_current(ok)), IDX);
wkr     = 0.022;                                          % 구성국 GDP 합에서 한국 비중 (근사치)
L.gepux = (L.gepu - wkr*100*L.krepu/mean(L.krepu(year(IDX) <= 2015))) / (1 - wkr);

LT = struct2table(L);
miss = sum(isnan(LT{:,:}),1);
if any(miss)
    error('결측 있음: %s', strjoin(LT.Properties.VariableNames(miss > 0), ', '));
end


%% 강건성·외부변수 (원단위)

kI = year(IDX)*12 + month(IDX);

cds = sx('BBG-BBG-KOREA_CDS_USD_SR_5Y_Corp__(R2)');
[cds_m, cds_n] = mmean(cds, IDX);
k0 = year(min(cds.d))*12 + month(min(cds.d));
k1 = year(max(cds.d))*12 + month(max(cds.d));
cds_n(kI < k0 | kI > k1) = NaN;
cds_i = cds_m;
sel = kI >= k0;
cds_i(sel) = fillmissing(cds_m(sel),'linear','EndValues','nearest');   % 관측 0건 월은 선형보간

X = struct();
X.cds5       = cds_i;
X.cds5_nobs  = cds_n;
X.fx_eop     = mlast(sx('NECOS-731U003-D-0000003'), IDX);
X.brent      = align_m(struct('d',mc_d,'v',mc.oil), IDX);
X.chn_imp    = align_m(cpb_row(cpbf,'trade_out','mgz_cn_qnmi_sn'), IDX);
X.vkospi     = align_m(struct('d',vk_d,'v',vk.('종가_평균')), IDX);
X.k200_eop   = mlast(k200, IDX);
X.mfg        = align_m(struct('d',mc_d,'v',mc.kr_mfg), IDX);
X.retail     = align_m(struct('d',mc_d,'v',mc.kr_retail), IDX);
X.equip      = align_m(struct('d',mc_d,'v',mc.kr_equip), IDX);
X.us_ffr     = align_m(struct('d',mc_d,'v',mc.us_ffr), IDX);
X.dxy_eop    = align_m(struct('d',rd_d,'v',rd.dxy_eop), IDX);
X.spread_bbb = align_m(struct('d',rd_d,'v',rd.spread_bbb), IDX);
X.msb1y      = align_m(struct('d',rd_d,'v',rd.msb1y), IDX);
X.cpi_nsa    = align_m(sx('NECOS-901U009-M-0'), IDX);
XT = struct2table(X);


%% VAR 시트: (이름, LEVEL 열, 변환)

VS = { 'lusip','usip','log';  'lchn','chn','log';    'loil','oil','log';
       'us2y','us2y','lvl';   'us_ssr','us_ssr','lvl';  'ebp','ebp','lvl';     'lvix','vix','log';
       'lusepu','usepu','log'; 'ldxy','dxy','log';   'gz','gz','lvl';
       'luscpi','uscpi','log';
       'lwip','wip','log';    'wsir','wsir','lvl';   'lwcpi','wcpi','log';
       'lgepu','gepu','log';  'lgepux','gepux','log';
       'lip','ip','log';      'lcpi','cpi','log';    'kr_call','kr_call','lvl';
       'spread','spread','lvl'; 'lfx','fx','log';    'lkrepu','krepu','log' };
DUMMIES = [2020 3; 2020 4; 2020 5; 2020 6];

V = table(IDX, ym, 'VariableNames', {'date','ym'});
for k = 1:size(VS,1)
    x = L.(VS{k,2});
    if strcmp(VS{k,3},'log'), x = 100*log(x); end
    V.(VS{k,1}) = x;
end
for k = 1:size(DUMMIES,1)
    V.(sprintf('d%dm%d',DUMMIES(k,1),DUMMIES(k,2))) = double(IDX == datetime(DUMMIES(k,1),DUMMIES(k,2),1));
end
vn = V.Properties.VariableNames(3:end);
if any(isnan(V{:,vn}),'all'), error('VAR 값에 결측이 있다'); end


%% META

META = {
 'lusip','VAR','글로벌','미국 산업생산 (SA)','0929_data.xlsx','BBG IP Index','지수','월','100×ln'
 'lchn','VAR','글로벌','중국 산업생산 (SA, 수입가중)','CPB-world-trade-monitor-july-2026.xlsx','ipz_cn_qnmi_sm','2021=100','월','100×ln'
 'loil','VAR','글로벌','두바이유 현물','0929_data.xlsx','NECOS 701U003 D 4010102','USD/배럴','일별 → 월평균','100×ln'
 'us2y','VAR','글로벌','미 국채 2년 (CMT)','0929_data.xlsx','FRED GS2','%','월','수준'
 'us_ssr','VAR','글로벌','미국 그림자금리 (Krippner SSR)','SSR_Estimates_20260828.xlsx','US SSR','%','월평균','수준'
 'ebp','VAR','글로벌','GZ excess bond premium (강건성)','ebp_csv.csv','Fed FEDS Notes ebp','%p','월','수준'
 'lvix','VAR','글로벌','VIX','0929_data.xlsx','BBG VIX Index','지수','일별 → 월평균','100×ln'
 'lusepu','VAR','글로벌','미국 EPU (News)','US_Policy_Uncertainty_Data.xlsx','Main News Index','지수','월','100×ln'
 'ldxy','VAR','글로벌','ICE 달러인덱스 (원화 미포함 6개 통화)','RATE_DXY.xlsx ← Investing.com 일별','US Dollar Index (DXY)','지수','일별 → 월평균','100×ln'
 'gz','VAR','글로벌','GZ credit spread','ebp_csv.csv','Fed FEDS Notes gz_spread','%p','월','수준'
 'luscpi','VAR','글로벌','미국 소비자물가지수 총지수 (SA)','CPIAUCSL.xlsx','FRED CPIAUCSL','1982-84=100','월 (2025M10 로그 선형보간)','100×ln'
 'lwip','VAR','글로벌','World 산업생산 (미·유로·일·중, 무역가중)','CPB-world-trade-monitor-july-2026.xlsx, 미일중유럽_교역액_억달러_월별.xlsx','ipz_us·e6·jp·cn_qnmi_sm','2000M1=100','월, 로그증가율 가중평균 누적','100×ln'
 'wsir','VAR','글로벌','World 금리 (미·유로·일 그림자금리, 중국 정책금리, 무역가중)','SSR_Estimates_20260828.xlsx, BIS_CN_policy_rate.xlsx, 미일중유럽_교역액_억달러_월별.xlsx','Krippner SSR, BIS WS_CBPOL M CN','%','월평균 (중국은 월말)','수준'
 'lwcpi','VAR','글로벌','World 소비자물가 (미·유로·일·중, SA, 무역가중)','CPIAUCSL.xlsx, Haver_world_data.xlsx, 미일중유럽_교역액_억달러_월별.xlsx','CPIAUCSL, H023HICP, JPCIJ2, H924PC','2000M1=100','월, 로그증가율 가중평균 누적','100×ln'
 'lgepu','VAR','글로벌','글로벌 EPU (GDP 가중, 한국 포함)','Global_Policy_Uncertainty_Data.xlsx','GEPU_current','지수','월','100×ln'
 'lgepux','VAR','글로벌','글로벌 EPU에서 한국 몫을 뺀 것 (강건성, 한국 비중 2.2% 근사)','Global_Policy_Uncertainty_Data.xlsx, Korea_Policy_Uncertainty_Data.xlsx','GEPU_current, SK EPU','지수','월','100×ln'
 'lip','VAR','한국','전산업생산지수 (농림어업 제외, SA)','0929_data.xlsx','NECOS 901U033 M A00-2','2020=100','월','100×ln'
 'lcpi','VAR','한국','소비자물가지수 총지수 (X-13 계절조정 D11)','CPI_SA.xlsx ← EViews X-13 (1990M1–2026M9)','NECOS 901U009 M 0','2020=100','월','100×ln'
 'kr_call','VAR','한국','콜금리 1일 전체거래','call.xlsx','NECOS 817U002 D 010101000','%','일별 → 월평균','수준'
 'spread','VAR','한국','회사채 AA- 3년 − 국고 3년','RATE_DXY.xlsx ← 1016_rate.xlsx','NECOS 721U001 M 7020000 − 5020000','%p','월','수준'
 'lfx','VAR','한국','원/달러 종가 15:30','0929_data.xlsx','NECOS 731U003 D 0000003','원','일별 → 월평균','100×ln'
 'lkrepu','VAR','한국','한국 EPU (Baker-Bloom-Davis)','Korea_Policy_Uncertainty_Data.xlsx (원본 .xls를 변환)','SK EPU Index Entire Period','지수','월','100×ln'
 'd2020m3–d2020m6','VAR','더미','COVID 월 더미 (두 블록 모든 식)','—','—','0/1','—','—'
 'cds5','EXTRA','외부변수','한국 CDS 5년 (USD, SR, D14)','0929_data.xlsx','BBG KOREA CDS USD SR 5Y D14 Corp (R2)','bp','일별 → 월평균, 관측 0건 월은 선형보간','—'
 'cds5_nobs','EXTRA','외부변수','CDS 월별 관측일수 (5 미만이면 주의)','0929_data.xlsx','—','일','—','—'
 'fx_eop','EXTRA','강건성','원/달러 종가 15:30 월말','0929_data.xlsx','NECOS 731U003 D 0000003','원','일별 → 월말','—'
 'brent','EXTRA','강건성','브렌트유','MACRO.xlsx','FRED DCOILBRENTEU','USD/배럴','일별 → 월평균','—'
 'chn_imp','EXTRA','강건성','중국 수입물량 (SA)','CPB-world-trade-monitor-july-2026.xlsx','mgz_cn_qnmi_sn','2021=100','월','—'
 'vkospi','EXTRA','강건성','VKOSPI200','VKOSPI200_F.xlsx','KRX 코스피200 변동성지수','지수','일별 → 월평균','—'
 'k200_eop','EXTRA','외부변수','KOSPI200 월말','KOSPI200_DAILY.dta','KRX KOSPI200','지수','일별 → 월말','—'
 'mfg','EXTRA','강건성','광공업생산지수 (SA)','MACRO.xlsx','ECOS 901Y033 AB00-2','2020=100','월','—'
 'retail','EXTRA','2단계','소매판매액지수 (SA)','MACRO.xlsx','ECOS 901Y100 G0 T3','지수','월','—'
 'equip','EXTRA','2단계','설비투자지수 (SA)','MACRO.xlsx','ECOS 901Y066 I15B','지수','월','—'
 'us_ffr','EXTRA','참고','미 연방기금금리','MACRO.xlsx','FRED FEDFUNDS','%','월','—'
 'dxy_eop','EXTRA','강건성','ICE 달러인덱스 월말','RATE_DXY.xlsx ← Investing.com 일별','US Dollar Index (DXY)','지수','일별 → 월말','—'
 'spread_bbb','EXTRA','강건성','회사채 BBB- 3년 − AA- 3년 (2000M10부터)','RATE_DXY.xlsx ← 1016_rate.xlsx','NECOS 721U001 M 7030000 − 7020000','%p','월','—'
 'msb1y','EXTRA','강건성','통안증권 1년','RATE_DXY.xlsx ← 1016_rate.xlsx','NECOS 721U001 M 6010100','%','월','—'
 'cpi_nsa','EXTRA','참고','소비자물가지수 총지수 원계열 (계절조정 전)','0929_data.xlsx','NECOS 901U009 M 0','2020=100','월','—'
};
notes = {
 '표본 2000M1–2026M7 (319개월). 시작은 전산업생산, 끝은 KR EPU·EBP·중국 IP·한국 IP가 결정 (KR EPU, 미국 EPU 12/02 갱신).'
 'VAR 시트는 값이다(LEVEL을 위 VAR 변환 열대로 변환).'
 '변수 순서는 블록 순서(글로벌 → 한국)만 의미가 있다. 블록 안 순서는 식별에 영향 없음.'
 'gz는 ebp_csv.csv의 gz_spread. ebp는 강건성용으로 VAR 시트에 남겨 둔다.'
 '미국 버전 글로벌 금리는 us_ssr. us2y는 강건성용으로 VAR 시트에 남겨 둔다.'
 'luscpi의 2025M10은 원자료 미발표. 2025M9·M11 값의 로그 선형보간.'
 'world 글로벌 블록은 lusip·lchn·us2y·luscpi·lusepu 대신 lwip·wsir·lwcpi·lgepu를 쓴다. 나머지 글로벌 변수는 공통.'
 '무역비중은 한국의 대미·대EU27(영국 제외)·대일·대중 교역액 직전 12개월 합 기준. 유럽의 생산·물가·금리는 유로지역.'
 'spread는 RATE_DXY.xlsx(1016_rate.xlsx). 기존 SPREAD_LONG.xlsx와 2025M12까지 값이 같다.'
 'spread_bbb는 2000M10부터이고 BBB- 호가가 경직적이라 강건성 전용. RATE_DXY.xlsx는 prep_rate_dxy.py로 먼저 만든다.'
 'kr_call은 일별 단순평균. ECOS 월 통계(721Y001)와 차이 최대 0.08%p (2000–2025).'
 'lcpi는 원계열을 EViews X-13(log, X-11, TRAMO 자동)으로 1990M1–2026M9 전 기간 계절조정한 D11. 원계열은 EXTRA cpi_nsa.'
 'Stata: import excel using DATA_world.xlsx, sheet(VAR) firstrow clear → gen mdate = monthly(ym, "YM") → tsset mdate, monthly'
 '생성: replic_matlab\build_DATA_world_koo.m'
};


%% 기존 파일과 비교 후 쓰기

if isfile(OUT)
    old = readtable(OUT,'Sheet','VAR','VariableNamingRule','preserve');
    on  = old.Properties.VariableNames;
    cn  = setdiff(intersect(on, vn, 'stable'), {'date','ym'}, 'stable');
    if height(old) == T
        fprintf('\n기존 DATA_world.xlsx VAR 대비 최대 절대차이\n');
        for k = 1:numel(cn)
            fprintf('  %-8s %.3g\n', cn{k}, max(abs(old.(cn{k}) - V.(cn{k}))));
        end
    else
        fprintf('\n기존 DATA_world.xlsx와 행 수가 다르다 (%d → %d). 비교 생략\n', height(old), T);
    end
    nw = setdiff(vn, on, 'stable');
    if ~isempty(nw), fprintf('  새로 추가된 열: %s\n', strjoin(nw, ', ')); end
    copyfile(OUT, fullfile(DD,'DATA_world_prev.xlsx'));
    delete(OUT);
end

writetable(V, OUT, 'Sheet', 'VAR');
writetable([table(IDX, ym, 'VariableNames', {'date','ym'}), LT], OUT, 'Sheet', 'LEVEL');

M  = XT{:,:};
Cx = num2cell(M);
Cx(isnan(M)) = {[]};                                    % EXTRA 결측은 빈 칸
Ce = [ [{'date','ym'}, XT.Properties.VariableNames]; ...
       [cellstr(string(IDX,'yyyy-MM-dd')), cellstr(ym), Cx] ];
writecell(Ce, OUT, 'Sheet', 'EXTRA');

Cm = [{'변수','시트','블록','설명','원천 파일','계열 코드','단위','월 변환','VAR 변환'}; META];
Cm(end+2, 1) = {'비고'};
for k = 1:numel(notes), Cm(end+1, 1) = notes(k); end
writecell(Cm, OUT, 'Sheet', 'META');

fprintf('\n저장: %s  (%d개월, VAR %d열, EXTRA %d열)\n', OUT, T, numel(vn), width(XT));


%% 함수

function out = sys_export(f, sheet)
% 0929_data.xlsx, call.xlsx: 2열씩 (날짜, 값), 1행 = 계열 코드. 날짜·숫자가 아닌 행은 버린다
C = readcell(f, 'Sheet', sheet);
out = containers.Map('KeyType','char','ValueType','any');
for c = 1:2:size(C,2)-1
    code = C{1,c};
    if ~(ischar(code) || isstring(code)), continue; end
    dc = C(2:end,c);
    v  = cellfun(@num1, C(2:end,c+1));
    isd = cellfun(@(x) isa(x,'datetime'), dc);
    d = NaT(numel(dc),1);
    if any(isd)
        d(isd) = vertcat(dc{isd});
    else                                                % 날짜가 엑셀 일련번호로 읽힌 경우
        dn = cellfun(@num1, dc);
        ok0 = ~isnan(dn) & dn > 1000;
        d(ok0) = datetime(dn(ok0), 'ConvertFrom', 'excel');
    end
    ok = ~isnat(d) & ~isnan(v);
    [dd, o] = sort(dateshift(d(ok),'start','day'));
    vv = v(ok);
    out(char(code)) = struct('d', dd, 'v', vv(o));
end
end

function s = cpb_row(f, sheet, code)
% CPB 시트에서 계열 코드 행을 찾아 'YYYYmMM' 헤더 행과 맞춘다
C = readcell(f, 'Sheet', sheet);
S = strings(size(C));
isT = cellfun(@(x) ischar(x) || isstring(x), C);
S(isT) = string(C(isT));
[r, ~]   = find(S == code, 1);
[hr, hc] = find(S == "2000m01", 1);
if isempty(r) || isempty(hr), error('%s: %s 또는 헤더를 못 찾음', sheet, code); end
hdr = S(hr, hc:end);
val = cellfun(@num1, C(r, hc:end));
yy = str2double(extractBefore(hdr,'m'));  mm = str2double(extractAfter(hdr,'m'));
ok = ~isnan(yy) & ~isnan(mm) & ~isnan(val);
s = struct('d', datetime(yy(ok), mm(ok), 1)', 'v', val(ok)');
end

function x = align_m(s, IDX)
% 월초 날짜가 정확히 같은 값만 붙인다 (pandas 인덱스 정렬과 같음)
kI = year(IDX)*10000 + month(IDX)*100 + day(IDX);
k  = year(s.d)*10000 + month(s.d)*100 + day(s.d);     % datetime끼리 ismember 대신 숫자 키로 비교 (NaT는 NaN이라 안 붙음)
[tf, loc] = ismember(kI, k(:));
x = NaN(numel(IDX),1);
v = s.v(:);
x(tf) = v(loc(tf));
end

function [x, n] = mmean(s, IDX)
% 일별 → 월평균, n = 월별 관측 수
kI = year(IDX)*12 + month(IDX);
k  = year(s.d)*12 + month(s.d);
[tf, loc] = ismember(k, kI);
v = s.v(:);
x = accumarray(loc(tf), v(tf), [numel(IDX) 1], @mean, NaN);
n = accumarray(loc(tf), 1, [numel(IDX) 1]);
end

function x = mlast(s, IDX)
% 일별 → 월말 (그 달 마지막 관측)
kI = year(IDX)*12 + month(IDX);
[d, o] = sort(s.d);
v = s.v(:);  v = v(o);
[tf, loc] = ismember(year(d)*12 + month(d), kI);
loc = loc(tf);  v = v(tf);
[u, ia] = unique(loc, 'last');
x = NaN(numel(IDX),1);
x(u) = v(ia);
end

function d = todt(x)
if isdatetime(x)
    d = x;
elseif isnumeric(x)
    d = datetime(x, 'ConvertFrom', 'excel');
else
    d = datetime(x);
end
d = dateshift(d, 'start', 'day');
end

function y = num1(x)
if isnumeric(x) && isscalar(x)
    y = double(x);
elseif ischar(x) || isstring(x)
    y = str2double(x);
else
    y = NaN;
end
end

function s = read_dta118(f, vname, dname)
% Stata 118(.dta, LSF)에서 숫자 변수 vname과 'yyyy/MM/dd' 문자 날짜 dname만 읽는다
fid = fopen(f, 'r');
b = fread(fid, inf, '*uint8')';
fclose(fid);
t = char(b);
p = strfind(t, '<release>');   if ~strcmp(t(p(1)+9:p(1)+11), '118'), error('118 형식이 아님'); end
p = strfind(t, '<byteorder>'); if ~strcmp(t(p(1)+11:p(1)+13), 'LSF'), error('LSF가 아님'); end
p = strfind(t, '<K>');   K  = double(typecast(b(p(1)+3 + (0:1)), 'uint16'));
p = strfind(t, '<N>');   N  = double(typecast(b(p(1)+3 + (0:7)), 'uint64'));
p = strfind(t, '<map>'); mp = double(typecast(b(p(1)+5 + (0:111)), 'uint64'));   % 파일 오프셋 14개 (0부터)
vt = double(typecast(b(mp(3)+16 + (1:2*K)), 'uint16'));
nm = cell(1, K);
for k = 1:K
    c = char(b(mp(4)+10 + 129*(k-1) + (1:129)));
    nm{k} = c(1:find([c char(0)] == char(0), 1) - 1);
end
wfix = containers.Map({65526,65527,65528,65529,65530,32768}, {8,4,4,2,1,8});
w = zeros(1, K);
for k = 1:K
    if vt(k) <= 2045, w(k) = vt(k); else, w(k) = wfix(vt(k)); end
end
off = cumsum([0 w(1:end-1)]);
W = sum(w);
rows = reshape(b(mp(10)+6 + (1:N*W)), W, N)';
j = find(strcmp(nm, vname));  jd = find(strcmp(nm, dname));
if isempty(j) || isempty(jd), error('%s 또는 %s 변수가 없음', vname, dname); end
v = typecast(reshape(rows(:, off(j)+(1:8))', [], 1), 'double');
v(v >= 8.988e307) = NaN;                                % Stata 결측
ch = char(rows(:, off(jd)+(1:w(jd))));
ch(ch == char(0)) = ' ';
d = datetime(strtrim(cellstr(ch)), 'InputFormat', 'yyyy/MM/dd');
ok = ~isnat(d) & ~isnan(v);
[dd, o] = sort(d(ok));
vv = v(ok);
s = struct('d', dd, 'v', vv(o));
end

function S = strs(C)
% 셀 배열에서 글자 칸만 string으로, 나머지는 빈 문자열
S = strings(size(C));
isT = cellfun(@(x) ischar(x) || isstring(x), C);
S(isT) = strtrim(string(C(isT)));
end

function y = ymd1(x)
% 날짜(datetime 또는 'yyyy-MM-dd' 글자) → yyyymmdd, 아니면 NaN
y = NaN;
if isdatetime(x)
    y = year(x)*10000 + month(x)*100 + day(x);
elseif ischar(x) || isstring(x)
    p = regexp(char(x), '^(\d{4})-(\d{2})-(\d{2})', 'tokens', 'once');
    if ~isempty(p), y = str2double(p{1})*10000 + str2double(p{2})*100 + str2double(p{3}); end
end
end

function y = yr1(x)
% 연도 (datetime 또는 'yyyy-MM-dd' 글자)
y = floor(ymd1(x)/10000);
end
