function Qacc = DrawSigns_fast(B_draw, SIGMA_draw, S, hirfs, n, p, nex, NQ)
% 회전 NQ개를 한꺼번에 뽑아 부호제약을 통과한 Q만 돌려준다 (n × n × 통과 수)
% SignAndZeroRestrictions_flip.m을 NQ번 부른 것과 같은 분포. 영제약은 다루지 않는다
% Haar Q의 열은 순서를 바꿔도 분포가 같다. 그래서 제약이 많은 충격의 열부터 만들고, 어긋난 회전은 바로 버린다
% 충격 j의 제약이 전부 반대 부호면 그 열을 뒤집어 통과시킨다

P = chol(SIGMA_draw, 'lower');

% 축약형 이동평균 계수 (지평 0 ~ 최대)
Hm = max(hirfs);
C  = cell(Hm+1, 1);  C{1} = eye(n);
for h = 1:Hm
    C{h+1} = zeros(n);
    for l = 1:min(h, p)
        C{h+1} = C{h+1} + C{h-l+1} * B_draw(nex + n*(l-1) + (1:n), :);
    end
end
F = zeros(n*numel(hirfs), n);                    % 지평별 IRF를 세로로 쌓은 것. F*Q의 j열 = 충격 j의 반응
for i = 1:numel(hirfs)
    F(n*(i-1) + (1:n), :) = C{hirfs(i)+1}' * P;
end

nr = zeros(1, n);  Rj = cell(n, 1);
for j = 1:n
    if any(any(S{j}(:, 1:n))), error('A0 부호제약은 지원하지 않음'); end
    Rj{j} = S{j}(:, n+1:end) * F;
    nr(j) = size(S{j}, 1);
end
[~, ord] = sort(nr, 'descend');

Qacc = zeros(n, n, 0);
left = NQ;
while left > 0
    m = min(left, 50000);  left = left - m;
    Qs = cell(1, n);                             % ord 순서로 만든 열들 (각각 n × 남은 회전 수)
    for i = 1:n
        v = randn(n, m);
        for rep = 1:2                            % 그람-슈미트 두 번 (수치오차 방지)
            for k = 1:i-1
                v = v - Qs{k} .* sum(Qs{k} .* v, 1);
            end
        end
        v = v ./ sqrt(sum(v.^2, 1));
        if nr(ord(i)) > 0
            r = Rj{ord(i)} * v;
            up = all(r > 0, 1);  dn = all(r < 0, 1);
            v(:, dn) = -v(:, dn);
            ok = up | dn;
            v = v(:, ok);
            for k = 1:i-1, Qs{k} = Qs{k}(:, ok); end
            m = sum(ok);
            if m == 0, break; end
        end
        Qs{i} = v;
    end
    if m == 0, continue; end
    Qb = zeros(n, n, m);
    for i = 1:n, Qb(:, ord(i), :) = reshape(Qs{i}, n, 1, m); end
    Qacc = cat(3, Qacc, Qb);
end

end
