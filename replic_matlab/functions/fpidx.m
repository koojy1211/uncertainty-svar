function j = fpidx(IR, w)
% Fry-Pagan(2011) 중앙값 목표 모형: 가중 중앙값 IRF와의 표준화 거리 제곱합이 가장 작은 드로우 번호
% svar_diff.do의 fpidx와 같은 계산
% IR: 드로우 × (변수·지평) IRF 행렬, w: 드로우별 가중치

w  = w(:) / sum(w);
nc = size(IR, 2);
md = zeros(1, nc);
for c = 1:nc
    md(c) = wquant(IR(:, c), w, 0.5);
end
m  = w' * IR;                          % 가중 평균
sd = sqrt(w' * (IR - m).^2);           % 가중 표준편차
sd(sd == 0) = 1;
[~, j] = min(sum(((IR - md) ./ sd).^2, 2));

end
