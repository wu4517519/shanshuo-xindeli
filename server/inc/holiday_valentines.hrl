%%----------------------------------------------------
%% 情人节大作战
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
%% 版本号
-define(M_HOLIDAY_VALENTINES_VER, 1).                  %% 版本号


-define(val_base_max_score, holiday_valentines_data:get_const(base_max_score)).  %% 基础积分上限
-define(val_score_item_id, holiday_valentines_data:get_const(score_item_id)).  %% 积分道具id
-define(holiday_val_item1, holiday_valentines_data:get_const(holiday_item1)).  %% 奶油道具id
-define(holiday_val_item2, holiday_valentines_data:get_const(holiday_item2)).  %% 糖果道具id
-define(holiday_val_item3, holiday_valentines_data:get_const(holiday_item3)).  %% 心形巧克力道具id
-define(holiday_val_score1, holiday_valentines_data:get_const(holiday_score1)).  %% 奶油对应贡献积分
-define(holiday_val_score2, holiday_valentines_data:get_const(holiday_score2)).  %% 糖果对应贡献积分
-define(holiday_val_score3, holiday_valentines_data:get_const(holiday_score3)).  %% 心形巧克力对应贡献积分

%% 合服目标数据
-record(m_holiday_valentines, {
      %% 版本号
      ver = ?M_HOLIDAY_VALENTINES_VER             ::pos_integer()
      %% 当前活动id
      ,camp_id = 0                      ::pos_integer()
      %% 已贡献积分
      ,score = 0                      ::pos_integer()
      %% 已领取奖励id
      ,reward = []                      ::list()
      %% 杂项
      ,ext = []                      ::list()
}).


