1. `getirf.m` (Mumtaz 원본)
$$\frac{\partial \Delta y_{i,t+h} / \partial \epsilon_t^{MP}}{\partial \Delta y_{1,t} / \partial \epsilon_t^{MP}}$$
2. `getirf_son_rev.m`
$$\frac{\sum^{H}_{h=0}{\partial \Delta k_{t+h} / \partial \epsilon_t^{gj}}}{\partial \Delta g_t^j / \partial \epsilon_t^{gj}}$$
3. `getirf_koo_v2.m` (처음 민감도 보고 버전)
$$\frac{\sum^{H}_{h=0}{\partial \Delta k_{t+h} / \partial \epsilon_t^{gj}}}{\sum^{H}_{h=0}{\partial \Delta g_{t+h}^j / \partial \epsilon_t^{gj}}}$$

