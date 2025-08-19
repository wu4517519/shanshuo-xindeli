%%----------------------------------------------------
%% 战力飞升礼包(0.1元)活动
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

%% 版本号
-define(M_HOLIDAY_DIME_VER, 1).  %% 基础数据版本号

%% 状态
-define(holiday_dime_status_not, 0).    %% 不可领取
-define(holiday_dime_status_act, 1).    %% 可领取
-define(holiday_dime_status_gain, 2).  %% 已领取

%% 战力飞升礼包
-record(m_holiday_dime, {
    ver = ?M_HOLIDAY_DIME_VER
    ,period = 0                 %% 周期
    ,end_time = 0               %% 结束时间
    ,is_buy = 0                 %% 是否激活
    ,award_list = []            %% 已领取的奖励列表[{Id, Status} | _]

    ,ext = []                    %% 杂项

}).

