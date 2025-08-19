%%----------------------------------------------------
% 萌新福利活动
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-define(m_welfare_ver, 1).           %% 版本号

%% 常量
-define(welfare_state_none, 0).           %% 不可领取
-define(welfare_state_award, 1).          %% 可领取
-define(welfare_state_finish, 2).         %% 已领取


%% 萌新福利
-record(m_welfare, {
    ver = ?m_welfare_ver
    ,statue = ?welfare_state_none
    ,quese_list = []    %% 任务列表
}).
