%%----------------------------------------------------
%  月基金
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(M_MONTH_FUND_VER, 1).  %% 副本基础数据版本号

%% 基金天数
-define(month_fund_days, 30).

-define(month_fund_status_none, 0).        % 未充值
-define(month_fund_status_reward, 1).      % 可领取
-define(month_fund_status_gain, 2).        % 已领取
-define(month_fund_status_ban, 3).         % 禁止充值

%% 角色基金信息
-record(m_month_fund, {
    ver = ?M_MONTH_FUND_VER
   ,list = []    %% 基金列表
}).

-record(month_fund, {
    id = 0
    ,status = ?month_fund_status_none  %% 领取状态
    ,start_time = 0    %% 激活时的位置 0是福利 1是图标
    ,end_time = 0      %% 结束时间
    ,reward_group_id = 0  %% 当前奖励ID
    ,gain_num = 0      %% 当前已领的天数
}).