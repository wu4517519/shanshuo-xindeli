%%----------------------------------------------------
% 月卡相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(MONTH_CARD_VER, 1).

%% 月卡天数
-define(month_card_days, 30).

%% 月卡状态
-define(month_card_status_none, 0).             % 未激活
-define(month_card_status_reward, 1).           % 可领取
-define(month_card_status_all, 2).              % 已领取

%% 月卡背包格子起始ID
-define(month_card1_package_init_id, 50000).    % 月卡1背包格子起始ID
-define(month_card2_package_init_id, 51000).    % 月卡1背包格子起始ID

%% 常量宏
-define(month_card1_package_vol, charge_data:get_const(month_card1_bag_num)). % 月卡1开启的格子数
-define(month_card2_package_vol, charge_data:get_const(month_card2_bag_num)). % 月卡2开启的格子数

%% 角色数据
-record(m_month_card, {
    ver = ?MONTH_CARD_VER
    ,card1_end_time = 0                     %% 1类月卡结束时间
    ,card2_end_time = 0                     %% 2类月卡结束时间
    ,card1_num = 0                          %% 1类月卡充值累计进度
    ,card2_num = 0                          %% 2类月卡充值累计进度
    ,card1_gain = 0                         %% 1类已领次数
    ,card2_gain = 0                         %% 2类已领次数
    ,card1_status = ?month_card_status_none %% 1类状态
    ,card2_status = ?month_card_status_none %% 2类状态
}).
