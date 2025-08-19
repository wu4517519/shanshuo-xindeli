%%----------------------------------------------------
%% 开服周卡
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

%% 版本号
-define(M_HOLIDAY_NEW_WEEK_CARD_VER, 1).  %% 基础数据版本号

%% 状态
-define(holiday_new_week_card_status_not, 0).    %% 不可领取
-define(holiday_new_week_card_status_act, 1).    %% 可领取
-define(holiday_new_week_card_status_gain, 2).  %% 已领取

%% 战力飞升礼包
-record(m_holiday_new_week_card, {
    ver = ?M_HOLIDAY_NEW_WEEK_CARD_VER
    ,camp_id = 0                 %% 当前活动id
    ,start_time = 0             %% 开启时间
    ,end_time = 0               %% 结束时间
    ,day = 0                    %% 可领取天数
    ,is_buy = 0                 %% 是否激活
    ,buy_time = 0                 %% 购买时间
    ,award_list = []            %% 已领取列表[Day | _]

    ,ext = []                    %% 杂项

}).

